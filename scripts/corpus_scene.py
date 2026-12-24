#!/usr/bin/env python3
"""corpus_scene.py DIR [PLAYERS GARDEN.json]: the bench scene of a folder of avatar files named corpus-N.glb, on stdout.

Alone, each file stands once before the eye in the bare meadow, between two phases of the meadow without it. With other
players, GARDEN is built first and all of them stand in view: the measured player wears the heaviest file and each other
the next."""
import json
import re
import sys
from pathlib import Path

SETTLE_S = 25
HOLD_S = 10
SPOT = [4.8, 5.8]
# Long enough to price every way of seven files, one at a time (Quality.People).
PRICED_S = 90
EYE, FACING, AWAY = [6, 1.65, 0], [26, 1.2, 0], [-14, 1.2, 0]


def hold(name: str) -> list[dict]:
    return [{"op": "label", "name": name}, {"op": "wait", "seconds": HOLD_S}, {"op": "label", "name": "-"}]


def capture(name: str) -> dict:
    return {"op": "capture", "name": name.replace("/", "-")}


def phase(name: str) -> list[dict]:
    return [*hold(name), capture(name)]


def alone(files: list[Path]) -> list[dict]:
    settle = {"op": "wait", "seconds": SETTLE_S}
    steps = [{"op": "label", "name": "-"}, {"op": "view", "ground": True, "eye": [3, 1.65, 4], "at": [SPOT[0], 1.3, SPOT[1]]},
             settle, *phase("corpus/none-before")]
    for f in files:
        number = f.stem.removeprefix("corpus-")
        steps += [{"op": "figures", "file": f"corpus:{f.name}", "spots": [SPOT]}, settle, *phase(f"corpus/{number}")]
        if (f.parent / f"recording-{number}").is_dir():
            steps += [{"op": "label", "name": "-"}, {"op": "reference", "recording": f"corpus:recording-{number}", "name": f"reference-{number}"}]
    return [*steps, {"op": "figures", "spots": []}, settle, *phase("corpus/none-after"), {"op": "quit"}]


def crowd(files: list[Path], players: int, garden: list[dict]) -> list[dict]:
    if len(files) < players:
        sys.exit(f"corpus_scene: {players} players need as many files, not {len(files)}")
    worn = [f"corpus:{f.name}" for f in sorted(files, key=lambda f: -f.stat().st_size)[:players]]
    built = garden[:next(i for i, s in enumerate(garden) if s["op"] == "view")]
    return [*built, {"op": "view", "ground": True, "eye": EYE, "at": FACING}, {"op": "wait", "seconds": SETTLE_S}, *phase("crowd/built-in"),
            {"op": "label", "name": "crowd/arriving", "arriving": True}, {"op": "wear", "file": worn[0], "unread": "built-in"}, {"op": "others_wear", "files": worn[1:]}, {"op": "wait", "seconds": PRICED_S}, *hold("crowd/facing"),
            {"op": "view", "ground": True, "eye": EYE, "at": AWAY}, {"op": "wait", "seconds": SETTLE_S}, *phase("crowd/away"),
            # Taken last: every frame until the last phase ends is the game's own.
            {"op": "view", "ground": True, "eye": EYE, "at": FACING}, {"op": "wait", "seconds": 2}, capture("crowd/facing"), {"op": "quit"}]


def main() -> None:
    numbered = {int(m[1]): p for p in Path(sys.argv[1]).iterdir() if (m := re.fullmatch(r"corpus-(\d+)\.glb", p.name))}
    files = [numbered[n] for n in sorted(numbered)]
    if not files:
        sys.exit(f"corpus_scene: no corpus-N.glb in {sys.argv[1]}")
    players = int(sys.argv[2]) if len(sys.argv) > 2 else 1
    print(json.dumps(crowd(files, players, json.loads(Path(sys.argv[3]).read_text())) if players > 1 else alone(files)))


if __name__ == "__main__":
    main()
