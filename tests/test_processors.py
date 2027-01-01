"""The engine counts the processors the game may run on, which size its worker pool, not all the machine has, nor the
fewer its main thread keeps to later (fast_cores.gd)."""
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPT = """extends SceneTree
func _init() -> void:
	print("processors: %d" % OS.get_processor_count())
	OS.execute("taskset", ["-p", "-c", OS.get_cmdline_user_args()[0], str(OS.get_process_id())])
	print("main thread on one: %d" % OS.get_processor_count())
	quit()
"""


class Processors(unittest.TestCase):
    def test_only_those_allowed_count(self):
        allowed = sorted(os.sched_getaffinity(0))
        with tempfile.TemporaryDirectory() as tmp:
            Path(tmp, "project.godot").write_text("config_version=5\n")
            Path(tmp, "count.gd").write_text(SCRIPT)
            for cores in allowed[:1], allowed[1::2] or allowed, allowed:
                ran = subprocess.run(["taskset", "-c", ",".join(map(str, cores)), "godot4", "--headless", "--path", tmp, "--script", "count.gd", "--", str(cores[0])],
                                     capture_output=True, text=True, timeout=120)
                self.assertIn(f"processors: {len(cores)}\nmain thread on one: {len(cores)}\n", ran.stdout, ran.stderr)


if __name__ == "__main__":
    unittest.main()
