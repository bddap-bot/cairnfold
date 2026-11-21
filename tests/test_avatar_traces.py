from pathlib import Path
import subprocess
import tempfile
import unittest

ROOT = Path(__file__).resolve().parents[1]


def run(*args, cwd=ROOT):
    done = subprocess.run(args, cwd=cwd, capture_output=True, text=True, timeout=1800)
    out = done.stdout + done.stderr
    if done.returncode or "SCRIPT ERROR" in out:
        raise AssertionError(f"{' '.join(map(str, args))} exited {done.returncode}:\n{out[-4000:]}")
    return out


class AvatarTraces(unittest.TestCase):
    def test_the_game_runs_the_fixture_as_the_core_does(self):
        built = subprocess.run(["scripts/avatar_core.sh", "reference"], cwd=ROOT, capture_output=True, text=True, timeout=1800)
        self.assertEqual(built.returncode, 0, built.stderr[-4000:])
        core = built.stdout.strip()
        with tempfile.TemporaryDirectory() as game:
            run("godot4", "--headless", "--path", ROOT / "game", "--script", ROOT / "scripts/avatar_run.gd", "--",
                core, "res://addons/avatar_workshop/unity-synthetic.glb", game)
            print(run("python3", ROOT / "scripts/avatar_traces.py", core, game))


if __name__ == "__main__":
    unittest.main()
