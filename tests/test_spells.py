import json
import re
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).parent.parent
sys.path.insert(0, str(ROOT / "scripts"))
import spells  # noqa: E402


def spell(id_, seconds, waited, down=()):
    return {"id": id_, "from": 3, "lowest": 5, "why": "missed", "seconds": seconds, "down": list(down), "held_s": {"no room": seconds},
            "waited_s": waited, "reads_ms": {step: -1.0 for step in waited}, "reckoned": []}


class Spells(unittest.TestCase):
    def run_of(self, *seconds):
        return [{"t": 100.0 + i, "label": "-", **({"spells": list(s)} if s else {})} for i, s in enumerate(seconds)]

    def judged(self, run):
        with tempfile.TemporaryDirectory() as folder:
            path = Path(folder) / "run.json"
            path.write_text(json.dumps(run))
            result = subprocess.run([sys.executable, spells.__file__, path], capture_output=True, text=True)
            self.assertEqual(result.stderr, "")
            return result.returncode, result.stdout

    def test_each_fall_is_told_once_as_it_last_stood(self):
        run = self.run_of([spell(1, 0.5, {"3": 0.5}, [3])], [spell(1, 1.2, {"3": 1.2}), spell(2, 0.1, {"4": 0.1}, [4])], [spell(2, 1.1, {"4": 1.1}, [4])], [])
        found = spells.spells(run)
        self.assertEqual([(s["id"], s["at_s"], s["seconds"]) for s in found], [(1, 99.5, 1.2), (2, 100.9, 1.1)])
        self.assertEqual(self.judged({"seconds": run})[0], 0)
        self.assertIn("2 falls of the ladder, 0 with", self.judged({"spells": found})[1])

    def test_a_step_down_too_long_fails_though_the_others_are_back_or_the_run_ended_first(self):
        for down in ([], [3]):
            with self.subTest(down=down):
                code, said = self.judged({"seconds": self.run_of([spell(1, 14.0, {"3": 10.5, "4": 6.0}, down)])})
                self.assertEqual(code, 1)
                self.assertIn("LATE", said)
                self.assertIn("down still, steps 3" if down else "back after 14.0 s", said)

    def test_one_late_run_of_two_fails_whichever_is_read_last(self):
        slow = spell(1, 12.0, {"3": 10.1, "4": 6.0}) | {"reads_ms": {"3": 9.9, "4": -1.0}, "reckoned": [3], "at_s": 1.0}
        with tempfile.TemporaryDirectory() as folder:
            runs = [Path(folder) / name for name in ("slow.json", "fine.json")]
            for path, fall in zip(runs, (slow, spell(1, 10.0, {"3": 10.0}) | {"at_s": 1.0})):
                path.write_text(json.dumps({"spells": [fall]}))
            for order in (runs, runs[::-1]):
                result = subprocess.run([sys.executable, spells.__file__, *order], capture_output=True, text=True)
                self.assertEqual((result.returncode, result.stdout.count(" LATE")), (1, 1))
                self.assertIn("1 falls of the ladder, 1 with", result.stdout)
                self.assertIn("4: 6.0 s, 3: 10.1 s at about 9.9 ms", result.stdout)

    def test_a_long_fall_with_no_room_is_told_apart(self):
        code, said = self.judged({"seconds": self.run_of([spell(1, 40.0, {"3": 9.5}, [3])])})
        self.assertEqual(code, 0)
        self.assertIn("1 more lasted that long in all", said)
        self.assertNotIn("more lasted", self.judged({"seconds": self.run_of([spell(1, 9.0, {"3": 9.0})])})[1])

    def test_it_judges_by_the_games_own_limit(self):
        source = (ROOT / "game/src/quality.gd").read_text()
        self.assertEqual(float(re.findall(r"const RECOVERY_SECONDS := ([\d.]+)", source)[0]), spells.LIMIT_S)


if __name__ == "__main__":
    unittest.main()
