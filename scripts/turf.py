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
PEBBLES = 620
LEAVES = [(1500, 60, 0.30), (1300, 60, 0.50), (900, 56, 0.74), (420, 52, 1.0)]


def blade(rng, length, light):
    """Where a stroke falls, its tone there, and how light it is as a whole."""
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
    across = np.arange(-6, 6.1, 0.5)[:, None]
    on = np.abs(across) <= half
    u = (px - np.sin(way) * across)[on].astype(int) % SIDE
    v = (py + np.cos(way) * across)[on].astype(int) % SIDE
    # Dark at the root, light at the tip, one side of the fold in shade.
    tone = light * (0.55 + 0.55 * t) * np.where(across > 0, 1.06, 0.92)
    return (v, u), tone[on], light


def leaf(rng, length, light):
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
    return ((v[on] + int(y)) % SIDE, (u[on] + int(x)) % SIDE), tone[on], light


def mat(stroke, layers):
    rng = np.random.default_rng(3)
    img = np.full((SIDE, SIDE), 0.16)
    lightness = np.zeros((SIDE, SIDE))
    for count, length, light in layers:
        for _ in range(count):
            at, tone, whole = stroke(rng, length, light)
            img[at] = tone
            lightness[at] = whole
    img, lightness = (a.reshape(SIDE // 2, 2, SIDE // 2, 2).mean((1, 3)) for a in (img, lightness))
    # Half on average, so it scales a colour without changing it.
    # Each whole stroke's lightness by rank: at a share of 0.3, the darkest three tenths of the mat lie under it.
    rank = lightness.ravel().argsort().argsort().reshape(lightness.shape) / lightness.size
    return np.clip(img * 0.5 / img.mean(), 0, 1), rank


def earth():
    """Seamless mottling under scattered pebbles, for the ground wherever no grass covers it."""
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
    out = 0.36 + 0.28 * (out - out.min()) / (out.max() - out.min())
    v, u = np.mgrid[-9:10, -9:10]
    for _ in range(PEBBLES):
        x, y = rng.integers(0, side, 2)
        turn = rng.uniform(0, np.pi)
        size = rng.uniform(2.0, 7.5)
        along = (u * np.cos(turn) + v * np.sin(turn)) / size
        across = (v * np.cos(turn) - u * np.sin(turn)) / (size * rng.uniform(0.6, 0.9))
        far = np.hypot(along, across)
        at = (v + y) % side, (u + x) % side
        # Lit from above, in a rim of its own shade.
        out[at] = np.where(far < 1, rng.uniform(0.5, 0.85) - 0.12 * v / size, np.where(far < 1.35, out[at] * 0.72, out[at]))
    return np.clip(out, 0, 1)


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
    (out / "turf.png").write_bytes(png(mat(blade, BLADES)[0], earth()))
    (out / "leaves.png").write_bytes(png(*mat(leaf, LEAVES)))


if __name__ == "__main__":
    main()
