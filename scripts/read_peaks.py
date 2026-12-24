#!/usr/bin/env python3
"""read_peaks.py CORPUS_DIR BUDGET_MB... [--files N...] [--times N] [--jobs N]: what reading each corpus-N.glb holds.

In shell.nix, after scripts/local_game.sh. Each file is read at each texture budget (Avatar.texture_budget: what a
device's memory leaves one player's images), in a game of its own, drawn by lavapipe so that what the graphics card
holds counts, as it does on a headset. The peak is the most resident memory the reads added, the file's bytes and the
two figures a player's own body stands in included. Exits 1 where a peak passes what the read is gated at
(Avatar.needs) or a file is not read."""
import argparse
import json
import os
import re
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
MB = 1 << 20


def read(path: Path, budget: int, display: str) -> dict:
    with tempfile.TemporaryDirectory() as home:
        env = {**os.environ, "XDG_DATA_HOME": home, "READ_PEAK_FILE": str(path), "READ_PEAK_BUDGET": str(budget * MB),
               "DISPLAY": display, "VK_ICD_FILENAMES": os.environ["CAIRNFOLD_LAVAPIPE"], "VK_DRIVER_FILES": os.environ["CAIRNFOLD_LAVAPIPE"]}
        run = subprocess.run(["godot4", "--path", ROOT / "game", "--xr-mode", "off", "--resolution", "64x64", "--script", ROOT / "scripts/read_peak.gd"],
                             env=env, capture_output=True, text=True, errors="replace")
    line = next((x for x in run.stdout.splitlines() if x.startswith("READ_PEAK ")), None)
    if line is None:
        sys.exit(f"read_peaks: {path.name} at {budget} MB printed no peak:\n{run.stdout[-2000:]}{run.stderr[-2000:]}")
    return json.loads(line.removeprefix("READ_PEAK "))


def main() -> None:
    args = argparse.ArgumentParser()
    args.add_argument("corpus", type=Path)
    args.add_argument("budgets", type=int, nargs="+")
    args.add_argument("--files", type=int, nargs="+", help="these corpus numbers alone")
    args.add_argument("--times", type=int, default=1, help="reads of each, the highest peak kept")
    args.add_argument("--jobs", type=int, default=1)
    given = args.parse_args()
    given.corpus = given.corpus.resolve()
    files = sorted((p for p in given.corpus.iterdir() if re.fullmatch(r"corpus-\d+\.glb", p.name)), key=lambda p: int(p.stem[7:]))
    files = [p for p in files if not given.files or int(p.stem[7:]) in given.files]
    if not files:
        sys.exit(f"read_peaks: no such corpus-N.glb in {given.corpus}")
    screen = subprocess.Popen(["Xvfb", "-displayfd", "1", "-screen", "0", "64x64x24", "-nolisten", "tcp"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
    over = []
    try:
        display = f":{screen.stdout.readline().strip()}"
        print(f"{'file':14} {'budget':>6} {'MB':>5} {'textures':>8} {'peak':>6} {'gated at':>8} {'s':>6}  peaks")
        runs = [(p, b) for b in given.budgets for p in files]
        with ThreadPoolExecutor(given.jobs) as pool:
            reads = [[pool.submit(read, p, b, display) for _ in range(given.times)] for p, b in runs]
            for (path, budget), times in zip(runs, reads):
                gots = [t.result() for t in times]
                got = max(gots, key=lambda g: g["peak"])
                mb = {k: round(got[k] / MB) for k in ("size", "textures", "peak", "needs")}
                peaks = " ".join(str(round(g["peak"] / MB)) for g in gots)
                print(f"{path.name:14} {budget:6} {mb['size']:5} {mb['textures']:8} {mb['peak']:6} {mb['needs']:8} {got['ms'] / 1000:6.1f}  {peaks}", flush=True)
                if not all(g["read"] for g in gots) or got["peak"] > got["needs"]:
                    over.append(f"{path.name} at {budget} MB")
    finally:
        screen.kill()
    if over:
        sys.exit("read_peaks: past its gate or not read: " + ", ".join(over))


if __name__ == "__main__":
    main()
