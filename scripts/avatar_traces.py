#!/usr/bin/env python3
"""avatar_traces.py CORE_RUN GAME_RUN [TOLERANCE]: the game's run (scripts/avatar_run.gd) against the core's own.

Each change log is replayed frame by frame and every value compared on every frame: animator parameters and node
local poses (as matrices) within TOLERANCE, layer states exactly. Exit 1 past it."""
import gzip
import math
import pathlib
import sys


def rows(path):
    path = pathlib.Path(path)
    text = gzip.open(path.with_suffix(".tsv.gz"), "rt") if not path.exists() else open(path)
    with text as f:
        for line in f:
            frame, key, value = line.rstrip("\n").split("\t", 2)
            yield int(frame), key, value


def frames(log, keep):
    by = {}
    for frame, key, value in log:
        if keep(key):
            by.setdefault(frame, []).append((key, value))
    return by


def compare(core, game, differ):
    a, b = {}, {}
    worst, where, compared = 0.0, None, 0
    for frame in sorted(set(core) | set(game)):
        changed = set()
        for key, value in core.get(frame, []):
            a[key] = value
            changed.add(key)
        for key, value in game.get(frame, []):
            b[key] = value
            changed.add(key)
        for key in changed:
            d = differ(a.get(key), b.get(key))
            d = d if math.isfinite(d) else float("inf")
            compared += 1
            if d > worst:
                worst, where = d, (frame, key, a.get(key), b.get(key))
    return worst, where, compared


def number(x, y):
    if x is None or y is None:
        return float("inf")
    return abs(float(x) - float(y))


def matrix(text):
    p0, p1, p2, x, y, z, w, s0, s1, s2 = [float(c) for c in text.split(",")]
    n = (x * x + y * y + z * z + w * w) ** 0.5
    x, y, z, w = x / n, y / n, z / n, w / n
    r = [[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
         [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
         [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]]
    scale = (s0, s1, s2)
    return [r[i][j] * scale[j] for i in range(3) for j in range(3)] + [p0, p1, p2]


def pose(x, y):
    """A pose as the matrix it makes: TRS with a mirrored scale decomposes more than one way."""
    if x is None or y is None:
        return float("inf")
    return max(abs(a - b) for a, b in zip(matrix(x), matrix(y)))


def state(x, y):
    return 0.0 if x == y else float("inf")


def main():
    core, game = sys.argv[1], sys.argv[2]
    tolerance = float(sys.argv[3]) if len(sys.argv) > 3 else 1e-4
    checks = [
        ("animator parameters", frames(rows(f"{core}/params.tsv"), lambda k: True), frames(rows(f"{game}/params.tsv"), lambda k: True), number),
        ("layer states", frames(rows(f"{core}/states.tsv"), lambda k: True), frames(rows(f"{game}/states.tsv"), lambda k: True), state),
        ("node local poses", frames(rows(f"{core}/output.tsv"), lambda k: k.startswith("local:")), frames(rows(f"{game}/locals.tsv"), lambda k: True), pose),
    ]
    failed = False
    for name, a, b, differ in checks:
        worst, where, compared = compare(a, b, differ)
        ok = worst <= tolerance and compared > 0
        failed |= not ok
        print(f"{name}: {compared} values over {len(set(a) | set(b))} frames, worst {worst:.3g}{'' if ok else f' at {where}'}")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
