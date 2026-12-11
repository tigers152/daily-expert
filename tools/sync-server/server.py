#!/usr/bin/env python3
"""Know-It-All progress sync server for the Mac mini (SYNC_SPEC.md).

Stdlib only. Storage and merge:
  <data>/<learner>/progress.json      the merged envelope the mini holds
  <data>/<learner>/snapshots/DATE.json  daily snapshot, newest 30 kept
The merge itself is done by kia-merge, built from the app's own ProgressMerge, so the mini and the
phone run the same rules. This script only moves bytes, checks the token and keeps snapshots.

  python3 tools/sync-server/server.py init-token      create the shared token (prints it once)
  python3 tools/sync-server/server.py serve           run on 0.0.0.0:8765 (use --host 127.0.0.1 to test)

Endpoints: GET /progress?learner=default, POST /progress (body: device envelope), GET /health.
Every request except /health needs the header X-KIA-Token. Run `serve` only on a network you trust.
"""
import argparse, datetime, hmac, json, os, pathlib, re, secrets, subprocess, sys, tempfile
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import urlparse, parse_qs

SCHEMA = 1
MAX_BODY = 2_000_000
LEARNER = re.compile(r"^[A-Za-z0-9_-]{1,40}$")
ROOT = pathlib.Path(__file__).resolve().parents[2]
DEFAULT_DATA = pathlib.Path.home() / "Library" / "Application Support" / "KnowItAll-sync"
DEFAULT_MERGE = ROOT / "KnowItAll" / ".build" / "release" / "kia-merge"


def atomic_write(path: pathlib.Path, data: bytes):
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=path.parent)
    with os.fdopen(fd, "wb") as f:
        f.write(data)
    os.replace(tmp, path)


def make_handler(data_dir, merge_bin, token):
    class H(BaseHTTPRequestHandler):
        server_version = "kia-sync/1"

        def log_message(self, fmt, *a):  # one line per request, never the body or the token
            sys.stderr.write("%s %s\n" % (self.log_date_time_string(), fmt % a))

        def send(self, code, body=b"", ctype="application/json"):
            self.send_response(code)
            self.send_header("Content-Type", ctype)
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

        def err(self, code, msg):
            self.send(code, json.dumps({"error": msg}).encode())

        def authed(self):
            sent = self.headers.get("X-KIA-Token", "")
            return token is None or hmac.compare_digest(sent.encode(), token.encode())

        def learner_path(self, learner):
            if not LEARNER.match(learner):
                return None
            return data_dir / learner / "progress.json"

        def do_GET(self):
            u = urlparse(self.path)
            if u.path == "/health":
                return self.send(200, b'{"ok":true}')
            if u.path != "/progress":
                return self.err(404, "not found")
            if not self.authed():
                return self.err(401, "bad token")
            p = self.learner_path(parse_qs(u.query).get("learner", ["default"])[0])
            if p is None:
                return self.err(400, "bad learner")
            if not p.exists():
                return self.err(404, "no progress yet")
            self.send(200, p.read_bytes())

        def do_POST(self):
            u = urlparse(self.path)
            if u.path != "/progress":
                return self.err(404, "not found")
            if not self.authed():
                return self.err(401, "bad token")
            n = int(self.headers.get("Content-Length") or 0)
            if n <= 0 or n > MAX_BODY:
                return self.err(413, "body size")
            body = self.rfile.read(n)
            try:
                env = json.loads(body)
                if int(env.get("schema", 0)) > SCHEMA:
                    return self.err(409, "newer schema")
                learner = env.get("learnerId", "default")
            except Exception:
                return self.err(400, "bad envelope")
            p = self.learner_path(learner)
            if p is None:
                return self.err(400, "bad learner")
            cur = str(p) if p.exists() else "-"
            r = subprocess.run([str(merge_bin), cur], input=body, capture_output=True, timeout=30)
            if r.returncode == 3:
                return self.err(409, "newer schema")
            if r.returncode != 0:
                sys.stderr.write("kia-merge failed: %s\n" % r.stderr.decode()[:300])
                return self.err(400, "merge failed")
            atomic_write(p, r.stdout)
            snap = p.parent / "snapshots" / (datetime.date.today().isoformat() + ".json")
            atomic_write(snap, r.stdout)
            for old in sorted(snap.parent.glob("*.json"))[:-30]:
                old.unlink()
            self.send(200, r.stdout)

    return H


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("cmd", choices=["serve", "init-token"])
    ap.add_argument("--data", type=pathlib.Path, default=DEFAULT_DATA)
    ap.add_argument("--merge", type=pathlib.Path, default=DEFAULT_MERGE)
    ap.add_argument("--host", default="0.0.0.0")
    ap.add_argument("--port", type=int, default=8765)
    ap.add_argument("--no-auth", action="store_true", help="testing only")
    a = ap.parse_args()
    tok_file = a.data / "token"
    if a.cmd == "init-token":
        if tok_file.exists():
            sys.exit("token already exists at %s (delete it first to rotate)" % tok_file)
        a.data.mkdir(parents=True, exist_ok=True)
        tok = secrets.token_urlsafe(24)
        tok_file.write_text(tok)
        tok_file.chmod(0o600)
        print("Token created. Enter this in the app under Settings > Sync with the Mac mini:\n" + tok)
        return
    if not a.merge.exists():
        sys.exit("kia-merge not built. Run: cd KnowItAll && swift build -c release --product kia-merge -Xswiftc -enable-testing")
    token = None
    if not a.no_auth:
        if not tok_file.exists():
            sys.exit("no token yet. Run: python3 tools/sync-server/server.py init-token")
        token = tok_file.read_text().strip()
    srv = ThreadingHTTPServer((a.host, a.port), make_handler(a.data, a.merge, token))
    print("kia-sync listening on %s:%d, data in %s" % (a.host, a.port, a.data), flush=True)
    srv.serve_forever()


if __name__ == "__main__":
    main()
