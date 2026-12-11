#!/usr/bin/env python3
"""Tests for tools/import_batch.py. Run: python3 tools/test_import_batch.py"""
import copy, json, pathlib, shutil, subprocess, sys, tempfile, unittest

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import import_batch as ib

CONTENT = ib.CONTENT
RULES = ib.load_id_map()


def run(env, content, *flags):
    with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False) as f:
        json.dump(env, f)
    r = subprocess.run([sys.executable, str(HERE / "import_batch.py"), f.name, "--content", str(content), *flags],
                       capture_output=True, text=True)
    return r.returncode, r.stdout


def old_envelope(kia="KIA-100", lesson_id="e66", unit="test-unit"):
    """A lesson copied from native-app e67, rewritten in old numbering (old e66 is native e68)."""
    energy = json.loads((CONTENT / "energy.json").read_text())
    src = next(l for u in energy["units"] for l in u["lessons"] if l["id"] == "e67")
    l = copy.deepcopy(src)
    l["id"] = lesson_id
    for c in l["cards"] + l.get("review", []):
        if c.get("questionId"): c["questionId"] = c["questionId"].replace("e67.", lesson_id + ".")
    return {"kia": kia, "territory": "energy",
            "units": [{"id": unit, "title": "Test unit", "blurb": "A test.", "lessons": [l]}],
            "bridges": [{"from": lesson_id, "to": "g12", "line": "A test bridge."}]}


class MapIds(unittest.TestCase):
    def test_lesson_and_question_ids(self):
        m = lambda x: ib.map_id(x, RULES)
        self.assertEqual([m(x) for x in ["e20", "e21", "e25", "e66", "e335"]], ["e20", "e23", "e27", "e68", "e337"])
        self.assertEqual([m(x) for x in ["g36", "g37", "g41", "g71", "g340"]], ["g36", "g39", "g43", "g73", "g342"])
        self.assertEqual([m(x) for x in ["h1", "h66", "h290"]], ["h1", "h66", "h290"])
        self.assertEqual(m("e21.q1"), "e23.q1")
        self.assertEqual(m("g37.r3"), "g39.r3")

    def test_ids_that_are_not_lessons_are_untouched(self):
        m = lambda x: ib.map_id(x, RULES)
        for x in ["gc4", "ec1.q2", "hc10", "d12a", "d12a.q1", "grid.network.path", "witness-and-record", None]:
            self.assertEqual(m(x), x)

    def test_matches_what_the_reconcile_pr_did(self):
        spec = json.loads((HERE / "id-map.json").read_text())["map"]
        for old, new in spec.items():
            self.assertEqual(ib.map_id(old, RULES), new)


class Import(unittest.TestCase):
    def setUp(self):
        self.tmp = pathlib.Path(tempfile.mkdtemp())
        self.content = self.tmp / "Content"
        shutil.copytree(CONTENT, self.content)

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def test_old_numbered_envelope_lands_at_the_next_free_id(self):
        code, out = run(old_envelope(), self.content)
        self.assertEqual(code, 0, out)
        energy = json.loads((self.content / "energy.json").read_text())
        lessons = [l for u in energy["units"] for l in u["lessons"]]
        self.assertEqual(lessons[-1]["id"], "e68")
        self.assertTrue(all(c["questionId"].startswith("e68.") for c in lessons[-1]["cards"] if c.get("questionId")))
        self.assertEqual(energy["units"][-1]["id"], "test-unit")
        bridges = json.loads((self.content / "bridges.json").read_text())
        self.assertIn({"from": "e68", "to": "g12", "line": "A test bridge."}, bridges)

    def test_dry_run_writes_nothing(self):
        before = (self.content / "energy.json").read_text()
        code, out = run(old_envelope(), self.content, "--dry-run")
        self.assertEqual(code, 0, out)
        self.assertEqual((self.content / "energy.json").read_text(), before)

    def test_second_import_is_rejected(self):
        self.assertEqual(run(old_envelope(), self.content)[0], 0)
        code, out = run(old_envelope(), self.content)
        self.assertEqual(code, 1)
        self.assertIn("REJECTED", out)

    def test_an_old_id_that_maps_onto_an_existing_lesson_is_rejected(self):
        code, out = run(old_envelope(lesson_id="e21"), self.content)  # old e21 is native e23, already there
        self.assertEqual(code, 1)
        self.assertIn("e23", out)

    def test_appending_into_a_unit_that_is_not_last_is_rejected(self):
        code, out = run(old_envelope(unit="benchmarks"), self.content)
        self.assertEqual(code, 1)
        self.assertIn("not the last unit", out)

    def test_native_numbering_is_left_alone(self):
        env = old_envelope(kia="KIA-343", lesson_id="e68")
        for l in env["units"][0]["lessons"]:
            for c in l["cards"] + l["review"]:
                if c.get("questionId"): c["questionId"] = c["questionId"].replace("e66.", "e68.")
        env["bridges"][0]["from"] = "e68"
        code, out = run(env, self.content)
        self.assertEqual(code, 0, out)
        energy = json.loads((self.content / "energy.json").read_text())
        self.assertEqual([l["id"] for u in energy["units"] for l in u["lessons"]][-1], "e68")


if __name__ == "__main__":
    unittest.main(verbosity=2)
