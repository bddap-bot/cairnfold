import pathlib
import subprocess
import tempfile
import unittest

SCRIPT = """extends SceneTree
func _init() -> void:
	for i in 2000:
		print("line %d" % i)
	if OS.get_cmdline_user_args().has("killed"):
		printerr("last words")
		OS.kill(OS.get_process_id())
	quit()
"""


def logged(*args: str) -> list[str]:
    with tempfile.TemporaryDirectory() as tmp:
        at = pathlib.Path(tmp)
        (at / "project.godot").touch()
        (at / "print.gd").write_text(SCRIPT)
        subprocess.run(["godot4", "--headless", "--path", tmp, "--log-file", str(at / "out.log"), "--script", "print.gd", "--", *args],
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=600, check=False)
        return [line for line in (at / "out.log").read_text().splitlines() if line.startswith(("line ", "last "))]


class Log(unittest.TestCase):
    """scripts/engine.patch writes the log file on a thread of its own."""

    lines = [f"line {i}" for i in range(2000)]

    def test_quit_keeps_every_line_in_order(self) -> None:
        self.assertEqual(logged(), self.lines)

    def test_an_error_is_in_the_file_before_the_game_can_die(self) -> None:
        self.assertEqual(logged("killed"), [*self.lines, "last words"])


if __name__ == "__main__":
    unittest.main()
