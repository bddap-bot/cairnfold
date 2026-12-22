#!/usr/bin/env python3
"""corpus_scene.py DIR: the bench scene of a folder of avatar files named corpus-N.glb, on stdout.

Each file stands once before the eye in the bare meadow, between two phases of the meadow without it."""
import json
import re
import sys
from pathlib import Path

SETTLE_S = 25
HOLD_S = 10
SPOT = [4.8, 5.8]


def phase(name: str) -> list[dict]:
    return [{"op": "label", "name": name}, {"op": "wait", "seconds": HOLD_S}, {"op": "label", "name": "-"},
            {"op": "capture", "name": name.replace("/", "-")}]


def main() -> None:
    folder = Path(sys.argv[1])
    numbers = sorted(int(m[1]) for p in folder.iterdir() if (m := re.fullmatch(r"corpus-(\d+)\.glb", p.name)))
    if not numbers:
        sys.exit(f"corpus_scene: no corpus-N.glb in {folder}")
    settle = {"op": "wait", "seconds": SETTLE_S}
    steps = [{"op": "label", "name": "-"}, {"op": "view", "ground": True, "eye": [3, 1.65, 4], "at": [SPOT[0], 1.3, SPOT[1]]},
             settle, *phase("corpus/none-before")]
    for n in numbers:
        steps += [{"op": "figures", "file": f"corpus:corpus-{n}.glb", "spots": [SPOT]}, settle, *phase(f"corpus/{n}")]
    print(json.dumps([*steps, {"op": "figures", "spots": []}, settle, *phase("corpus/none-after"), {"op": "quit"}]))


if __name__ == "__main__":
    main()
