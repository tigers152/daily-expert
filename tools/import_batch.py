#!/usr/bin/env python3
"""Import one KIA batch envelope into KnowItAll/KnowItAll/Content.

Usage: python3 tools/import_batch.py envelope.json [--dry-run] [--numbering old|native] [--content DIR]
Validates the whole envelope first and writes nothing if any rule fails.
Rules follow the KIA-028 sprint contract (Todoist "KIA-028 READ FIRST").

Numbering: envelopes through KIA-342 use the old lesson numbering (the Mac mini build 0.32 and ChatGPT's
envelopes). They are mapped to native-app numbering with tools/id-map.json before anything is checked:
lesson ids, question ids (e21.q1 becomes e23.q1), checkpoint requires, bridge ends, fix targets and
supplementalReview keys. Later envelopes are already in native-app numbering. Override with --numbering.
After a successful import run: node tools/validate-native.mjs --update-baseline, then the engine tests.
"""
import json, sys, copy, pathlib, re

ROOT = pathlib.Path(__file__).resolve().parent.parent
CONTENT = ROOT / "KnowItAll" / "KnowItAll" / "Content"
LAST_OLD_KIA = 342
_ID = re.compile(r"^([egh])(\d+)(\..*)?$")

def load_id_map():
    spec = json.loads((ROOT / "tools" / "id-map.json").read_text())
    return {t: (v["fromOld"], v["shift"]) for t, v in spec["territories"].items()}

def map_id(x, rules):
    """Old numbering to native-app numbering for a lesson id or a question id. Anything else is unchanged."""
    if not isinstance(x, str): return x
    m = _ID.match(x)
    if not m: return x
    terr = {"e": "energy", "g": "grid", "h": "history"}[m.group(1)]
    start, shift = rules[terr]
    n = int(m.group(2))
    return f"{m.group(1)}{n + shift if n >= start else n}{m.group(3) or ''}"

def map_envelope(env, rules):
    """Return a copy of the envelope with every lesson reference mapped. Text is never touched."""
    e = copy.deepcopy(env)
    def card(c):
        if c.get("questionId"): c["questionId"] = map_id(c["questionId"], rules)
    for u in e.get("units", []):
        for l in u.get("lessons", []):
            l["id"] = map_id(l["id"], rules)
            for c in l.get("cards", []) + l.get("review", []) + l.get("supplementalReview", []): card(c)
    e["supplementalReview"] = {map_id(k, rules): v for k, v in (e.get("supplementalReview") or {}).items()}
    for cards in e["supplementalReview"].values():
        for c in cards: card(c)
    for cp in e.get("checkpoints", []):
        cp["requires"] = [map_id(r, rules) for r in cp.get("requires", [])]
    for b in e.get("bridges", []):
        b["from"], b["to"] = map_id(b["from"], rules), map_id(b["to"], rules)
    for f in e.get("fixes", []):
        f["lessonId"] = map_id(f.get("lessonId"), rules)
        if f.get("questionId"): f["questionId"] = map_id(f["questionId"], rules)
    return e
TERRITORY_FILES = {"grid": "grid.json", "energy": "energy.json", "history": "history.json", "discovery": "discovery.json"}
TERRITORY_META = {"discovery": {"id": "discovery", "name": "Field Book Discoveries", "icon": "sparkle.magnifyingglass"}}
DASHES = ("—", "–")

def load(name, default=None):
    p = CONTENT / name
    if not p.exists():
        return copy.deepcopy(default)
    return json.loads(p.read_text())

def dump(name, obj):
    (CONTENT / name).write_text(json.dumps(obj, indent=1, ensure_ascii=False))

def scored(cards):
    return [c for c in cards if c.get("kind") != "concept"]

def check_card(c, where, errs):
    k = c.get("kind")
    if k not in ("concept", "mcq", "tf", "match", "order"):
        errs.append(f"{where}: unknown kind {k}"); return
    if k == "concept":
        if not c.get("body"): errs.append(f"{where}: concept without body")
        return
    for f in ("questionId", "objectiveId"):
        if not c.get(f): errs.append(f"{where}: scored card missing {f}")
    if k == "mcq":
        o, a = c.get("options") or [], c.get("answer")
        if not isinstance(a, int) or isinstance(a, bool) or not (0 <= a < len(o)) or len(o) < 2:
            errs.append(f"{where} {c.get('questionId')}: mcq answer out of range")
    elif k == "tf":
        if not isinstance(c.get("answer"), bool): errs.append(f"{where} {c.get('questionId')}: tf answer not boolean")
    elif k == "match":
        p = c.get("pairs") or []
        if len(p) < 2 or any(len(x) != 2 for x in p): errs.append(f"{where} {c.get('questionId')}: match needs 2+ pairs")
        elif len({x[1] for x in p}) != len(p): errs.append(f"{where} {c.get('questionId')}: match targets not unique")
    elif k == "order":
        if len(c.get("items") or []) < 3: errs.append(f"{where} {c.get('questionId')}: order needs 3+ items")

def dash_scan(obj, where, errs):
    if isinstance(obj, str):
        if any(d in obj for d in DASHES): errs.append(f"{where}: dash in \"{obj[:50]}\"")
    elif isinstance(obj, dict):
        for k, v in obj.items():
            if k not in ("url",): dash_scan(v, where, errs)
    elif isinstance(obj, list):
        for v in obj: dash_scan(v, where, errs)

def all_question_ids(territories, checkpoints):
    ids = set()
    for t in territories.values():
        for u in t["units"]:
            for l in u["lessons"]:
                for c in l["cards"] + l.get("review", []) + l.get("supplementalReview", []):
                    if c.get("questionId"): ids.add(c["questionId"])
    for cp in checkpoints:
        for c in cp.get("cards", []) + cp.get("review", []):
            if c.get("questionId"): ids.add(c["questionId"])
    return ids

def main():
    global CONTENT
    argv = sys.argv[1:]
    opts = {}
    for flag in ("--numbering", "--content"):
        if flag in argv:
            i = argv.index(flag); opts[flag] = argv[i + 1]; del argv[i:i + 2]
    args = [a for a in argv if not a.startswith("--")]
    dry = "--dry-run" in argv
    if "--content" in opts: CONTENT = pathlib.Path(opts["--content"])
    env = json.loads(pathlib.Path(args[0]).read_text())
    kia = env.get("kia", "?")
    errs, notes = [], []
    m = re.match(r"KIA-(\d+)", kia)
    numbering = opts.get("--numbering") or ("old" if m and int(m.group(1)) <= LAST_OLD_KIA else "native")
    if numbering == "old":
        env = map_envelope(env, load_id_map()); notes.append("mapped old numbering to native-app numbering")

    territories = {k: load(f) for k, f in TERRITORY_FILES.items() if (CONTENT / f).exists()}
    checkpoints = load("checkpoints.json", [])
    bridges = load("bridges.json", [])
    voice = load("atlas_voice.json")
    existing_q = all_question_ids(territories, checkpoints)
    lesson_ids = {l["id"] for t in territories.values() for u in t["units"] for l in u["lessons"]}
    unit_ids = {u["id"]: t for t in territories.values() for u in t["units"]}
    new_q = {}
    dash_scan(env, kia, errs)

    # Append-only: tools/content-ids.baseline.json fixes the order of existing lessons, so new lessons must go
    # at the very end of a territory, with ids above everything already there.
    if env.get("units") and env.get("territory") in territories:
        tt = territories[env["territory"]]
        # Discovery uses topic-and-letter IDs (d12a). Only spine lessons have numeric ranks.
        spine_numbers = (
            int(lesson["id"][1:])
            for unit in tt["units"]
            for lesson in unit["lessons"]
            if re.fullmatch(r"[egh]\d+", lesson["id"])
        )
        top = max(spine_numbers, default=0)
        for u in env["units"]:
            if u["id"] in {x["id"] for x in tt["units"]} and tt["units"][-1]["id"] != u["id"]:
                errs.append(f"unit {u['id']} is not the last unit of {env['territory']}: appending would reorder lessons")
            for l in u.get("lessons", []):
                if re.match(r"^[egh]\d+$", l.get("id", "")) and int(l["id"][1:]) <= top:
                    errs.append(f"{kia} {l['id']}: id is not above the highest existing id (e.g. {l['id'][0]}{top})")

    tname = env.get("territory")
    if env.get("units"):
        if tname not in TERRITORY_FILES: errs.append(f"unknown territory {tname}")
        elif tname not in territories:
            if tname in TERRITORY_META:
                territories[tname] = dict(TERRITORY_META[tname], units=[]); notes.append(f"created territory {tname}")
            else: errs.append(f"territory file for {tname} missing")
    for u in env.get("units", []):
        if u["id"] not in unit_ids and not (u.get("title") and u.get("blurb")):
            errs.append(f"unit {u['id']}: new unit needs title and blurb")
        if u["id"] in unit_ids and tname in territories and unit_ids[u["id"]] is not territories[tname]:
            errs.append(f"unit {u['id']} belongs to another territory")
        for l in u.get("lessons", []):
            w = f"{kia} {l.get('id')}"
            for f in ("id", "title", "icon", "hook", "outro", "cards"):
                if not l.get(f): errs.append(f"{w}: missing {f}")
            if l.get("id") in lesson_ids: errs.append(f"{w}: lesson id already exists")
            guided_obj, review_obj = set(), set()
            for i, c in enumerate(l.get("cards", [])):
                check_card(c, f"{w} card {i}", errs)
                if c.get("kind") != "concept": guided_obj.add(c.get("objectiveId"))
            for i, c in enumerate(l.get("review", [])):
                check_card(c, f"{w} review {i}", errs)
                review_obj.add(c.get("objectiveId"))
            for o in guided_obj - review_obj - {None}:
                errs.append(f"{w}: objective {o} has no review question")
            for c in scored(l.get("cards", []) + l.get("review", [])):
                q = c.get("questionId")
                if q in existing_q or q in new_q: errs.append(f"{w}: questionId {q} already used")
                new_q[q] = w
            lesson_ids.add(l.get("id"))

    for lid, cards in (env.get("supplementalReview") or {}).items():
        if lid not in lesson_ids: errs.append(f"supplementalReview: unknown lesson {lid}")
        for i, c in enumerate(cards):
            check_card(c, f"supplemental {lid} {i}", errs)
            q = c.get("questionId")
            if q in existing_q or q in new_q: errs.append(f"supplemental {lid}: questionId {q} already used")
            new_q[q] = lid

    cp_ids = {c["id"] for c in checkpoints}
    for cp in env.get("checkpoints", []):
        w = f"checkpoint {cp.get('id')}"
        if cp.get("id") in cp_ids: errs.append(f"{w}: id exists")
        if cp.get("afterUnit") not in unit_ids and cp.get("afterUnit") not in {u["id"] for u in env.get("units", [])}:
            errs.append(f"{w}: unknown afterUnit {cp.get('afterUnit')}")
        for r in cp.get("requires", []):
            if r not in lesson_ids: errs.append(f"{w}: requires unknown lesson {r}")
        d, a = scored(cp.get("cards", [])), scored(cp.get("review", []))
        if len(d) != 3 or len(a) != 3: errs.append(f"{w}: needs exactly 3 decisions and 3 alternates")
        elif [c.get("objectiveId") for c in d] != [c.get("objectiveId") for c in a]:
            errs.append(f"{w}: alternates not in the same objective order")
        for i, c in enumerate(cp.get("cards", []) + cp.get("review", [])):
            check_card(c, f"{w} {i}", errs)
            q = c.get("questionId")
            if c.get("kind") != "concept":
                if q in existing_q or q in new_q: errs.append(f"{w}: questionId {q} already used")
                new_q[q] = w

    for b in env.get("bridges", []):
        if b.get("from") not in lesson_ids or b.get("to") not in lesson_ids:
            errs.append(f"bridge {b.get('from')}->{b.get('to')}: lesson does not exist yet")

    fixes = env.get("fixes", [])
    for f in fixes:
        target = None
        for t in territories.values():
            for u in t["units"]:
                for l in u["lessons"]:
                    if l["id"] == f.get("lessonId"):
                        for c in l["cards"] + l.get("review", []) + l.get("supplementalReview", []):
                            if c.get("questionId") == f.get("questionId") or (not f.get("questionId") and c.get("title") == f.get("cardTitle")):
                                target = c
        for cp in checkpoints:
            if cp["id"] == f.get("lessonId"):
                for c in cp.get("cards", []) + cp.get("review", []):
                    if c.get("questionId") == f.get("questionId"): target = c
        if target is None: errs.append(f"fix {f.get('lessonId')} {f.get('questionId')}: card not found"); continue
        if target.get(f["field"]) != f.get("old"):
            errs.append(f"fix {f.get('questionId')}.{f['field']}: old value does not match the app"); continue
        f["_target"] = target

    if errs:
        print(f"{kia}: REJECTED, {len(errs)} problem(s)")
        for e in errs: print("  -", e)
        sys.exit(1)

    # Apply
    added = 0
    if env.get("units"):
        t = territories[tname]
        by_id = {u["id"]: u for u in t["units"]}
        for u in env["units"]:
            if u["id"] in by_id:
                by_id[u["id"]]["lessons"].extend(u["lessons"])
            else:
                nu = {"id": u["id"], "title": u["title"], "blurb": u["blurb"], "lessons": u["lessons"]}
                t["units"].append(nu); by_id[u["id"]] = nu; notes.append(f"new unit {u['id']}")
            added += len(u["lessons"])
    for lid, cards in (env.get("supplementalReview") or {}).items():
        for t in territories.values():
            for u in t["units"]:
                for l in u["lessons"]:
                    if l["id"] == lid: l.setdefault("supplementalReview", []).extend(cards)
    for cp in env.get("checkpoints", []):
        checkpoints.append(cp)
    for b in env.get("bridges", []):
        bridges.append({"from": b["from"], "to": b["to"], "line": b["line"]})
    for f in fixes:
        f["_target"][f["field"]] = f["new"]
    for sit, lines in (env.get("voice") or {}).items():
        s = voice["situations"].setdefault(sit, {"trigger": sit.replace("_", " "), "lines": []})
        have = {x["id"] for x in s["lines"]}
        s["lines"].extend(x for x in lines if x["id"] not in have)

    summary = f"{kia}: OK, {added} lessons, {len(env.get('checkpoints', []))} checkpoints, {len(env.get('bridges', []))} bridges, {sum(len(v) for v in (env.get('supplementalReview') or {}).values())} supplemental, {len(fixes)} fixes, {sum(len(v) for v in (env.get('voice') or {}).values())} voice lines"
    if dry:
        print(summary + " (dry run, nothing written)"); return
    for k, t in territories.items(): dump(TERRITORY_FILES[k], t)
    dump("checkpoints.json", checkpoints); dump("bridges.json", bridges); dump("atlas_voice.json", voice)
    print(summary)
    for n in notes: print("  note:", n)

if __name__ == "__main__":
    main()
