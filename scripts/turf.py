#!/usr/bin/env python3
"""Writes game/textures/turf.png and leaves.png, the seamless mats the ground and the crowns are drawn with; run under nix-shell."""

import pathlib
import struct
import sys
import zlib

import numpy as np

# Drawn at twice the size it is kept at, so edges come out smooth.
SIDE = 1024
OUT = pathlib.Path(__file__).resolve().parent.parent / "game" / "textures"
# Deepest first: how many, how long in drawn texels, how light.
BLADES = [(1500, 68, 0.30), (1700, 80, 0.48), (1500, 92, 0.68), (700, 100, 0.92)]
LEAVES = [(1500, 60, 0.30), (1300, 60, 0.50), (900, 56, 0.74), (420, 52, 1.0)]


def blade(img, rng, length, light):
    x, y = rng.uniform(0, SIDE, 2)
    turn = rng.uniform(0, 2 * np.pi)
    long = length * rng.uniform(0.6, 1.3)
    bend = rng.uniform(-1.1, 1.1)
    wide = rng.uniform(3.2, 6.0)
    light *= rng.uniform(0.8, 1.2)
    t = np.linspace(0, 1, int(long * 1.5))
    way = turn + bend * t
    px = x + np.cumsum(np.cos(way)) * long / len(t)
    py = y + np.cumsum(np.sin(way)) * long / len(t)
    half = wide * np.sqrt(1 - t) * np.minimum(1, 0.5 + 3 * t)
    for across in np.arange(-6, 6.1, 0.5):
        on = np.abs(across) <= half
        u = (px - np.sin(way) * across)[on].astype(int) % SIDE
        v = (py + np.cos(way) * across)[on].astype(int) % SIDE
        # Dark at the root, light at the tip, one side of the fold in shade.
        img[v, u] = light * (0.55 + 0.55 * t[on]) * (1.06 if across > 0 else 0.92)


def leaf(img, rng, length, light):
    x, y = rng.uniform(0, SIDE, 2)
    turn = rng.uniform(0, 2 * np.pi)
    long = length * rng.uniform(0.7, 1.2)
    light *= rng.uniform(0.85, 1.15)
    v, u = np.mgrid[-length:length + 1, -length:length + 1]
    along = (u * np.cos(turn) + v * np.sin(turn)) / long + 0.5
    across = (v * np.cos(turn) - u * np.sin(turn)) / long
    half = 0.36 * np.sin(np.pi * np.clip(along, 0, 1) ** 0.8)
    on = (np.abs(across) < half) & (along > 0) & (along < 1)
    # Dark at the stalk, light at the tip, one side of the rib in shade.
    tone = light * (0.7 + 0.4 * along) * np.where(across > 0, 1.06, 0.88)
    img[(v[on] + int(y)) % SIDE, (u[on] + int(x)) % SIDE] = tone[on]


def mat(stroke, layers):
    rng = np.random.default_rng(3)
    img = np.full((SIDE, SIDE), 0.16)
    for count, length, light in layers:
        for _ in range(count):
            stroke(img, rng, length, light)
    img = img.reshape(SIDE // 2, 2, SIDE // 2, 2).mean((1, 3))
    # Half on average, so it scales a colour without changing it.
    return np.clip(img * 0.5 / img.mean(), 0, 1)


def earth():
    """Soft, seamless mottling, for the ground wherever no grass covers it."""
    rng = np.random.default_rng(5)
    side = SIDE // 2
    out = np.zeros((side, side))
    for octave, cells in enumerate([4, 8, 16, 32]):
        lattice = rng.uniform(-1, 1, (cells, cells))
        at = np.arange(side) * cells / side
        low = at.astype(int)
        t = at - low
        t = t * t * (3 - 2 * t)
        high = (low + 1) % cells
        rows = lattice[low] * (1 - t)[:, None] + lattice[high] * t[:, None]
        out += (rows[:, low] * (1 - t) + rows[:, high] * t) * 0.5**octave
    return (out - out.min()) / (out.max() - out.min())


def png(*channels):
    def chunk(kind, data):
        return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

    img = (np.stack(channels, -1) * 255 + 0.5).astype(np.uint8)
    rows = b"".join(b"\0" + row.tobytes() for row in img)
    # Grey, or grey and alpha.
    head = struct.pack(">IIBBBBB", img.shape[1], img.shape[0], 8, {1: 0, 2: 4}[len(channels)], 0, 0, 0)
    return b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", head) + chunk(b"IDAT", zlib.compress(rows, 9)) + chunk(b"IEND", b"")


def main():
    out = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else OUT
    (out / "turf.png").write_bytes(png(mat(blade, BLADES), earth()))
    (out / "leaves.png").write_bytes(png(mat(leaf, LEAVES)))


if __name__ == "__main__":
    main()
