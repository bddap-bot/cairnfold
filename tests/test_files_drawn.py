import json
import re
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).parent.parent
sys.path.insert(0, str(ROOT / "scripts"))
import files_drawn  # noqa: E402


def record(ways, late=0, own=False, phase="crowd/away", on_cpu=9.0):
    return {"budget_gpu_ms": 11.111, "arrival": {"late": 900}, "phases": {phase: {"late": late, "on_cpu_ms": on_cpu, "avatars": [
        {"file": "", "own": True, "way": "built-in"},
        *({"file": "corpus-1.glb", "own": own, "way": way, "held_out": held} for way, held in ways)]}}}


BUILT_IN = "as a built-in body"
DRAWN = ("the file plain", [["", 0.5, 1.0, 1.0, 3.0, "in the scene"]])
NAMED = (BUILT_IN, [["", 2.0, 1.0, 1.0, 3.0, "in the scene"]])


class FilesDrawn(unittest.TestCase):
    def judged(self, now, base=None):
        with tempfile.TemporaryDirectory() as folder:
            paths = [Path(folder) / "now.json", Path(folder) / "base.json"]
            for path, r in zip(paths, (now, base)):
                path.write_text(json.dumps(r))
            result = subprocess.run([sys.executable, files_drawn.__file__, paths[0], *(["--base", paths[1]] if base else [])], capture_output=True, text=True)
            self.assertEqual(result.stderr, "")
            return result.returncode, result.stdout

    def test_a_file_held_out_is_named_with_what_holds_it_out(self):
        for way, own, code in [
            (["", 2.0, 1.0, 1.0, 3.0, "in the scene"], False, 0),
            (["", 1.0, 4.0, 1.0, 3.0, "in the scene"], False, 0),
            (["", 1.0, 2.8, 1.0, 3.0, "in the scene"], False, 0),
            (["", 0.9, 2.8, 1.0, 3.0, "in the scene"], False, 0),
            (["", 0.9, 2.8, 1.0, 3.0, "in the scene"], True, 1),
            (["", 0.9, 2.7, 1.0, 3.0, "in the scene"], False, 1),
            (["", 2.0, 1.0, 1.0, 3.0, "off the view"], False, 1),
            (["", 3.1, 1.0, 1.0, 3.0, "off the view"], False, 0),
            (["", 0.1, 3.1, 1.0, 3.0, "off the view"], False, 0),
            (["", 2.0, 1.0, 1.0, 3.0, "off the view"], True, 0),
            (["", 0.0, 0.0, -0.1, 3.0, "unmeasured"], False, 1),
            (["", 0.0, 0.0, 0.1, 3.0, "unmeasured"], False, 1),
        ]:
            with self.subTest(way=way, own=own):
                result, said = self.judged(record([(BUILT_IN, [way])], own=own))
                self.assertEqual(result, code, said)
        self.assertEqual(self.judged(record([(BUILT_IN, [NAMED[1][0], ["#plain", 0.9, 2.7, 1.0, 3.0, "in the scene"]])]))[0], 1)
        self.assertIn("names no price", self.judged(record([(BUILT_IN, [])]))[1])
        self.assertEqual(self.judged(record([]))[0], 1)
        for way in ("the file plain", "its creator's fallback whole"):
            self.assertEqual(self.judged(record([(way, [])]))[0], 0)

    def test_the_files_drawn_are_counted_beside_the_bases(self):
        code, said = self.judged(record([DRAWN, NAMED]), record([DRAWN, DRAWN]))
        self.assertEqual(code, 0)
        self.assertIn("drawn from their files: 1, 2 in the base", said)

    def test_late_frames_are_held_to_the_base(self):
        for now, then, code in ((3, 3, 0), (4, 3, 1)):
            result, said = self.judged(record([DRAWN], now), record([DRAWN], then))
            self.assertEqual(result, code, said)
            self.assertIn("while files arrive: 900, 900", said)
        self.assertIn("no phase crowd/facing", self.judged(record([DRAWN]), record([DRAWN], phase="crowd/facing"))[1])

    def test_the_main_thread_is_held_to_its_line_where_a_file_is_drawn(self):
        for ways, on_cpu, code in (([DRAWN], 9.72, 0), ([DRAWN, NAMED], 9.73, 1), ([DRAWN], None, 1), ([NAMED], 9.73, 0)):
            result, said = self.judged(record(ways, on_cpu=on_cpu))
            self.assertEqual(result, code, said)

    def test_a_phase_without_a_file_is_held_to_no_line(self):
        both = record([DRAWN])
        both["phases"] |= record([NAMED], phase="crowd/facing", on_cpu=9.73)["phases"]
        result, said = self.judged(both)
        self.assertEqual(result, 0, said)

    def test_it_judges_by_the_games_own_factors(self):
        source = (ROOT / "game/src/quality.gd").read_text()
        for name in ("DEAR", "MAIN", "SLACK"):
            self.assertEqual(float(re.findall(rf"const {name} := ([\d.]+)", source)[0]), getattr(files_drawn, name))


if __name__ == "__main__":
    unittest.main()
