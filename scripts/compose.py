#!/usr/bin/env python3
"""Writes every sound in game/audio, deterministically; run under nix-shell."""

import json
import pathlib
import subprocess
import tempfile

import numpy as np

SR = 44100
TAIL = 3.0
ROOT = pathlib.Path(__file__).resolve().parent.parent / "game" / "audio"
STEMS = ("bed", "lead", "orn")
FESTIVE = "bells"
rng = np.random.default_rng(7)
# Its own generator, so the festive music changes no other sound.
frng = np.random.default_rng(67)

NAMES = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}
QUALITY = {
    "": [0, 4, 7], "m": [0, 3, 7], "7": [0, 4, 7, 10], "maj7": [0, 4, 7, 11],
    "m7": [0, 3, 7, 10], "m9": [0, 3, 7, 10, 14], "maj9": [0, 4, 7, 11, 14],
    "sus4": [0, 5, 7], "9": [0, 4, 7, 10, 14], "add9": [0, 4, 7, 14], "6": [0, 4, 7, 9],
}
B_MINOR = [11, 1, 2, 4, 6, 7, 9]


def pc(name):
    return (NAMES[name[0]] + name[1:].count("#") - name[1:].count("b")) % 12


def note(name):
    return 12 * (int(name[-1]) + 1) + pc(name[:-1])


def chord(spec):
    head, _, slash = spec.partition("/")
    root = head[:2] if len(head) > 1 and head[1] in "#b" else head[:1]
    pcs = {(pc(root) + i) % 12 for i in QUALITY[head[len(root):]]}
    bass = pc(slash or root)
    # A fixed window gives close voice leading for free: every chord tone sits in D3..C#4.
    return sorted(50 + (p - 50) % 12 for p in pcs), 35 + (bass - 35) % 12


# The two motifs, as (beat, beats, midi).
M1 = [(0, 1.5, 90), (3.5, 0.5, 83), (4, 1, 87), (7.5, 0.5, 85), (8, 1.5, 83), (11.5, 0.5, 83), (12, 1, 78)]
M2 = [(i * 0.5, 0.5, n) for i, n in enumerate([83, 86, 90, 86, 85, 86, 85, 86, 85, 86, 85, 86, 85, 86, 85])]


def moved(motif, at=0.0, shift=0, stretch=1.0, swap=None):
    out = []
    for b, d, n in motif:
        if swap and n % 12 == swap[0]:
            n += swap[1] - swap[0]
        out.append((at + b * stretch, d * stretch, n + shift))
    return out


def diatonic(motif, scale, steps):
    rel = [(p - 11) % 12 for p in scale]
    out = []
    for b, d, n in motif:
        octave, r = divmod(n - 11, 12)
        up, j = divmod(rel.index(r) + steps, 7)
        out.append((b, d, 11 + 12 * (octave + up) + rel[j]))
    return out


def _t(seconds):
    return np.arange(int(seconds * SR)) / SR


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def pluck(m, dur, vel, g=rng):
    f = hz(m)
    t = _t(dur + 2.0)
    out = np.zeros_like(t)
    for k in range(1, 9):
        fk = f * k * (1 + 0.0004 * k * k)
        if fk > 3000:
            break
        decay = (1.0 + 1.7 * (k - 1)) * (f / 300) ** 0.35
        out += k ** -1.9 * np.exp(-t * decay) * np.sin(2 * np.pi * fk * t + g.uniform(0, 6.28))
    out *= 1 - np.exp(-t / 0.005)
    out *= np.where(t > dur, np.exp(-(t - dur) / 0.35), 1.0)
    return vel * out


def mallet(m, dur, vel, g=rng):
    f = hz(m)
    t = _t(dur + 1.5)
    out = np.exp(-t * 2.2) * np.sin(2 * np.pi * f * t) + 0.1 * np.exp(-t * 14) * np.sin(2 * np.pi * 4 * f * t)
    out *= 1 - np.exp(-t / 0.004)
    return vel * out


def flute(m, dur, vel, g=rng):
    f = hz(m)
    t = _t(dur + 0.6)
    depth = 0.0035 * np.clip((t - 0.3) / 0.5, 0, 1)
    ph = 2 * np.pi * f * np.cumsum(1 + depth * np.sin(2 * np.pi * 5.1 * t)) / SR
    tone = np.sin(ph) + 0.25 * np.sin(2 * ph) + 0.07 * np.sin(3 * ph)
    breath = _fft_lowpass(g.standard_normal(len(t)), min(3 * f, 2000)) * 0.05
    env = np.clip(t / 0.09, 0, 1) ** 2 * np.exp(-t * 0.25)
    env *= np.where(t > dur, np.exp(-(t - dur) / 0.12), 1.0)
    return vel * (tone + breath) * env


def pad(notes, dur, vel, g=rng):
    t = _t(dur + 2.5)
    out = np.zeros((len(t), 2))
    for m in notes:
        for detune, pan in ((-6, -0.6), (0, 0.0), (6, 0.6)):
            f = hz(m) * 2 ** (detune / 1200)
            ph = 2 * np.pi * f * t + g.uniform(0, 6.28)
            v = np.sin(ph) + 0.22 * np.sin(2 * ph) + 0.06 * np.sin(3 * ph)
            out += _pan(v, pan)
    env = np.clip(t / 1.4, 0, 1) ** 1.5 * np.where(t > dur, np.exp(-(t - dur) / 0.8), 1.0)
    env *= 1 + 0.08 * np.sin(2 * np.pi * 0.17 * t)
    return vel * out * env[:, None] / (3 * len(notes)) ** 0.5


def bass(m, dur, vel, g=rng):
    f = hz(m)
    t = _t(dur + 0.8)
    ph = 2 * np.pi * f * t
    v = np.sin(ph) + 0.14 * np.sin(2 * ph) + 0.03 * np.sin(3 * ph)
    env = np.clip(t / 0.03, 0, 1) * (0.55 + 0.45 * np.exp(-t * 1.2))
    env *= np.where(t > dur, np.exp(-(t - dur) / 0.2), 1.0)
    return vel * v * env


def bell(m, dur, vel, g=rng):
    """A small felted bell: near-harmonic partials, the upper ones gone within a fraction of a second."""
    f = hz(m)
    t = _t(dur + 2.0)
    out = np.zeros_like(t)
    for ratio, amp, decay in ((1.0, 1.0, 1.6), (2.0, 0.3, 4.0), (2.76, 0.12, 7.0), (4.07, 0.04, 11.0)):
        if f * ratio > 3000:
            break
        out += amp * np.exp(-t * decay) * np.sin(2 * np.pi * f * ratio * t + g.uniform(0, 6.28))
    out *= 1 - np.exp(-t / 0.003)
    return vel * out


def jingle(m, dur, vel, g=rng):
    """A shaken string of tiny bells, pitched low and rolled off by 2 kHz so it twinkles without a hiss."""
    t = _t(0.5)
    out = np.zeros_like(t)
    for _ in range(g.integers(4, 7)):
        f = hz(m) * g.uniform(0.97, 1.03) * g.choice([1.0, 1.26, 1.5])
        at = int(g.uniform(0, 0.05) * SR)
        tt = t[: len(t) - at]
        ring = np.exp(-tt * g.uniform(14, 22)) * (np.sin(2 * np.pi * f * tt) + 0.3 * np.sin(2 * np.pi * 2.4 * f * tt))
        out[at:] += ring * g.uniform(0.4, 1.0)
    return vel * _fft_lowpass(out * (1 - np.exp(-t / 0.002)), 2000)


INSTRUMENTS = {"pluck": pluck, "mallet": mallet, "flute": flute, "bass": bass, "bell": bell, "jingle": jingle}


def _fft_lowpass(x, cutoff, order=2):
    size = 1 << (len(x) - 1).bit_length()
    f = np.fft.rfftfreq(size, 1 / SR)
    gain = 1 / np.sqrt(1 + (f / cutoff) ** (2 * order))
    return np.fft.irfft(np.fft.rfft(x, size, axis=0) * (gain[:, None] if x.ndim == 2 else gain), size, axis=0)[: len(x)]


def _add(out, sig, at):
    out[at : at + len(sig)] += sig[: max(0, len(out) - at)]


def _pan(mono, p):
    a = (p + 1) * np.pi / 4
    return np.stack([mono * np.cos(a), mono * np.sin(a)], axis=1)


def _impulse(seconds=2.6):
    t = _t(seconds)
    chans = []
    for _ in range(2):
        noise = rng.standard_normal(len(t))
        spec = np.fft.rfft(noise)
        f = np.fft.rfftfreq(len(t), 1 / SR)
        bands = []
        # Highs die first, as in a soft room.
        for lo, hi, rt in ((0, 400, 2.2), (400, 1500, 1.6), (1500, 4000, 0.8), (4000, SR, 0.3)):
            band = np.fft.irfft(np.where((f >= lo) & (f < hi), spec, 0), n=len(t))
            bands.append(band * np.exp(-6.9 * t / rt))
        ir = sum(bands)
        ir[: int(0.018 * SR)] = 0
        chans.append(ir / np.sqrt((ir**2).sum()))
    return np.stack(chans, axis=1)


IR = _impulse()


def reverb(x, wet):
    return x * (1 - wet) + _convolve(x, IR) * wet * 1.4


def _valley(seconds, first, seed):
    """The open air's answer: a few soft returns off trees and slopes, then a dark tail."""
    g = np.random.default_rng(seed)
    t = _t(seconds)
    tail = _fft_lowpass(g.standard_normal(len(t)), 1100) * np.exp(-6.9 * t / seconds) * np.clip((t - first) / 0.05, 0, 1)
    ir = tail / np.sqrt((tail**2).sum())
    for at in first * np.array([1.0, 1.9, 3.1, 4.3]):
        if at < seconds:
            ir[int(at * SR)] += g.uniform(0.25, 0.5) * np.exp(-2.5 * at / seconds)
    return _fft_lowpass(ir, 1400)


NEAR = _valley(0.55, 0.035, 71)
FAR = _valley(1.8, 0.16, 73)


def outdoors(x, ir, wet):
    """`x` heard in the valley: what `ir` answers lies under it and dies away after it."""
    x = np.concatenate([x, np.zeros(len(ir))])
    out = x + _convolve(x, ir) * wet
    fade = int(0.08 * SR)
    out[-fade:] *= np.linspace(1, 0, fade)
    return out


class Section:
    """`season` names the Palette season whose piece it belongs to; a winter section carries the festive stem."""

    def __init__(self, name, season, bpm, beats, chords, beats_per_chord=4, g=rng):
        self.name, self.season, self.bpm, self.beats, self.g = name, season, bpm, beats, g
        self.meter = 3 if beats_per_chord % 3 == 0 else 4
        self.chords = []
        self.parts = {s: [] for s in STEMS + ((FESTIVE,) if season == "winter" else ())}
        at = 0.0
        for spec in chords:
            span = beats_per_chord
            if isinstance(spec, tuple):
                spec, span = spec
            notes, root = chord(spec)
            self.chords.append((at, span, notes))
            self.parts["bed"].append((at, span, notes, "pad", 0.17, 0.0))
            self.parts["bed"].append((at, span, [root], "bass", 0.2, 0.0))
            at += span

    def _g(self, stem):
        return frng if stem == FESTIVE else self.g

    def add(self, stem, events, inst, vel, pan=0.0, shift=0):
        g = self._g(stem)
        for b, d, n in events:
            if b < self.beats:
                self.parts[stem].append((b, d, [n + shift], inst, vel * g.uniform(0.85, 1.05), pan))
        return self

    def render(self):
        spb = 60 / self.bpm
        n = int((self.beats * spb + TAIL) * SR)
        stems = {}
        for stem, events in self.parts.items():
            g = self._g(stem)
            buf = np.zeros((n, 2))
            for b, d, notes, inst, vel, p in events:
                if inst == "pad":
                    sig = pad(notes, d * spb, vel, g)
                else:
                    sig = _pan(INSTRUMENTS[inst](notes[0], d * spb, vel, g), p)
                _add(buf, sig, max(0, int((b * spb + g.normal(0, 0.006) * (inst != "pad")) * SR)))
            stems[stem] = reverb(buf, 0.22 if stem == "bed" else 0.32)
        return stems


def ostinato(start, end, a, b, step=0.5):
    out, x, i = [], start, 0
    while x < end:
        out.append((x, step, a if i % 2 == 0 else b))
        x += step
        i += 1
    return out


def sections():
    D, Ds = 2, 3
    out = []

    s = Section("first-light", "spring", 100, 32, ["B", "G#m", "E", "F#", "B", "D#m", "E", "F#sus4"])
    s.add("lead", moved(M1, 0, -12), "pluck", 0.5, -0.15).add("lead", moved(M1, 16, -12), "pluck", 0.4, -0.15)
    s.add("orn", [(16, 4, note("D#4")), (20, 4, note("B3")), (24, 4, note("G#3")), (28, 4, note("A#3"))], "flute", 0.22, 0.3)
    out.append(s)

    s = Section("ostinato", "autumn", 108, 32, ["Bm", "G", "Em", "F#", "Bm", "G", "Em7", ("F#sus4", 2), ("F#", 2)])
    s.add("lead", moved(M2, 0, -12), "pluck", 0.42, -0.2).add("lead", moved(M2, 16, -12), "pluck", 0.38, -0.2)
    s.add("lead", [(8, 4, note("F#4")), (12, 2, note("E4")), (14, 2, note("D4")), (24, 4, note("F#4")), (28, 4, note("C#4"))], "flute", 0.3)
    s.add("orn", ostinato(8, 32, note("D4"), note("C#4")), "mallet", 0.22, 0.35)
    out.append(s)

    s = Section("waltz", "summer", 138, 48, ["B", "G#m", "E", "F#", "B", "D#m", ("E", 3), ("F#", 3), "B"], 6)
    for half, (inst, shift, vel) in enumerate((("pluck", -12, 0.42), ("flute", -24, 0.32))):
        long_notes = [n for _, d, n in M1 if d >= 1]
        pickups = [n for _, d, n in M1 if d < 1]
        base = half * 24
        for i, ln in enumerate(long_notes):
            s.add("lead", [(base + 6 * i, 4, ln)], inst, vel, shift=shift)
            if i < len(pickups):
                s.add("lead", [(base + 6 * i + 5, 1, pickups[i])], inst, vel * 0.8, shift=shift)
    for bar in range(16):
        notes, _ = chord(["B", "G#m", "E", "F#", "B", "D#m", "E", "B"][bar // 2])
        for beat in (1, 2):
            for n in notes[:3]:
                s.parts["bed"].append((bar * 3 + beat, 0.6, [n + 12], "pluck", 0.07, 0.25))
    out.append(s)

    s = Section("overlay-minor", "autumn", 104, 32, ["Bm", "Gmaj7", "Em7", "F#sus4", "Bm", "Gmaj7", "Em7", "F#"])
    s.add("orn", moved(M2[:4], 0, -24) + ostinato(2, 32, note("D4"), note("C#4")), "pluck", 0.2, 0.3)
    s.add("lead", moved(M1, 0, -12, swap=(Ds, D)), "flute", 0.34, -0.2)
    s.add("lead", moved(M1, 16, -12, swap=(Ds, D)), "pluck", 0.44, -0.2)
    out.append(s)

    s = Section("fragments", "late summer", 72, 32, [("Badd9", 8), ("Emaj7/B", 8), ("Badd9", 8), ("Bsus4", 4), ("B", 4)])
    s.add("lead", [(3.5, 0.5, note("B3")), (4, 3, note("D#4")), (11.5, 0.5, note("C#4")), (12, 3, note("B3")),
                   (19.5, 0.5, note("B3")), (20, 4, note("F#3"))], "flute", 0.34, -0.25)
    s.add("orn", [(7.5, 0.5, note("B4")), (8, 2, note("D#5")), (15.5, 0.5, note("C#5")), (16, 2, note("B4")),
                  (23.5, 0.5, note("B4")), (24, 3, note("F#4")), (28, 3, note("B3"))], "pluck", 0.3, 0.3)
    out.append(s)

    s = Section("relative", "late summer", 100, 32, ["D", "Bm", "G", "A", "D", "Bm7", "Gmaj7", ("Asus4", 2), ("A", 2)])
    s.add("lead", moved(diatonic(M2, B_MINOR, 2), 0, -24), "pluck", 0.45, -0.15)
    s.add("lead", moved(diatonic(moved(M1, swap=(Ds, D)), B_MINOR, 2), 16, -24), "flute", 0.36, -0.15)
    s.add("orn", ostinato(8, 32, note("E4"), note("F#4")), "mallet", 0.2, 0.35)
    out.append(s)

    s = Section("slow-reharm", "autumn", 84, 32, ["Emaj7", "D#m7", "C#m9", "F#sus4", "Gmaj7", "F#sus4", "Emaj7", "Bmaj9"])
    s.add("lead", moved(M1, 0, -24), "flute", 0.4).add("lead", moved(M1, 16, -24), "flute", 0.36)
    answers = {0: ("D#5", "B4"), 1: ("C#5", "A#4"), 2: ("B4", "G#4"), 3: ("A#4", "C#5"),
               4: ("B4", "D5"), 5: ("A#4", "C#5"), 6: ("G#4", "B4"), 7: ("A#4", "F#4")}
    for bar, (a, b) in answers.items():
        s.add("orn", [(bar * 4 + 2, 0.5, note(a)), (bar * 4 + 2.5, 1, note(b))], "pluck", 0.18, 0.35)
    out.append(s)

    s = Section("dorian", "late summer", 120, 32, ["Bm7", "E9", "Bm7", "E9", "Gmaj7", "A", "Bm7", "F#sus4"])
    s.add("orn", ostinato(0, 32, note("D4"), note("C#4"), 1.0), "mallet", 0.2, 0.3)
    for at in (0, 8):
        s.add("lead", moved(M2[:4], at, -12, 2) + [(at + 4, 3.5, note("C#5"))], "flute", 0.3, -0.2)
    s.add("lead", moved(M1, 16, -24, swap=(Ds, D)), "pluck", 0.46, -0.2)
    out.append(s)

    s = Section("overlay-major", "summer", 104, 32, ["B", "E/B", "G#m", "F#", "B", "E", "G#m7", ("F#sus4", 2), ("F#", 2)])
    s.add("orn", ostinato(0, 32, note("D#4"), note("C#4")), "mallet", 0.18, 0.35)
    s.add("lead", moved(M1, 0, -12), "pluck", 0.46, -0.2).add("lead", moved(M1, 16, -12), "flute", 0.34, -0.2)
    out.append(s)

    mirror = [(b, d, 59 + {0: 0, 2: 4, 3: 5, 4: 7, 7: 12}[k]) for (b, d, _), k in zip(M1, [0, 4, 2, 3, 4, 4, 7])]
    s = Section("mirror", "spring", 92, 32, ["B", "D#m", "Eadd9", "B", "B", "G#m", "Eadd9", "Bmaj7"])
    s.add("lead", mirror, "flute", 0.36, -0.2).add("lead", moved(mirror, 16), "pluck", 0.44, -0.25)
    s.add("orn", moved(M1, 16, -24), "flute", 0.26, 0.3)
    out.append(s)

    s = Section("canon", "spring", 96, 32, ["B", "G#m", "E", "F#", "B", "G#m", "E", "F#"])
    s.add("lead", moved(M1, 0, -12), "pluck", 0.46, -0.3).add("lead", moved(M1, 16, -12), "pluck", 0.38, -0.3)
    s.add("orn", moved(M1, 8, -24), "flute", 0.3, 0.35).add("orn", moved(M1, 24, -24), "flute", 0.26, 0.35)
    out.append(s)

    s = Section("lullaby", "winter", 80, 24, ["Bmaj9", "Emaj9/B", "G#m7", "F#sus4", ("Bmaj9", 8)])
    s.add("lead", [(0, 1.5, note("F#5")), (3.5, 0.5, note("B4")), (4, 1, note("D#5")), (7.5, 0.5, note("C#5")),
                   (8, 6, note("B4"))], "pluck", 0.36, -0.1)
    s.add("orn", [(11.5, 0.5, note("B3")), (12, 4, note("F#3")), (16, 6, note("B3"))], "flute", 0.26, 0.25)
    out.append(s)

    s = Section("snowfall", "winter", 88, 32, ["B", "Emaj7/B", "G#m7", "F#sus4", "Eadd9", "B/D#", "C#m7", "F#"], g=frng)
    s.add("lead", moved(M1, 0, -12), "flute", 0.34, -0.15).add("lead", moved(M1, 16, -12), "mallet", 0.4, -0.15)
    s.add("orn", ostinato(0, 32, note("F#4"), note("D#4"), 1.0), "pluck", 0.16, 0.3)
    s.add(FESTIVE, moved(M1, 16, -12), "bell", 0.1, 0.35)
    out.append(s)

    s = Section("hearth", "winter", 116, 48, ["B", "E", "G#m", "F#", "E", "B/D#", ("C#m7", 3), ("F#", 3), "B"], 6, g=frng)
    s.add("lead", moved(M2, 0, -12, swap=(D, Ds)) + moved(M2, 12, -12, swap=(D, Ds)), "pluck", 0.4, -0.2)
    s.add("lead", moved(M1, 24, -12, 1.5), "flute", 0.32, -0.2)
    s.add("orn", ostinato(24, 48, note("D#4"), note("C#4"), 1.5), "mallet", 0.18, 0.35)
    for at, span, notes in s.chords:
        for beat in range(0, span, 3):
            for n in notes[:3]:
                s.parts["bed"].append((at + beat + 1, 0.6, [n + 12], "pluck", 0.07, 0.25))
                s.parts["bed"].append((at + beat + 2, 0.6, [n + 12], "pluck", 0.06, 0.25))
    out.append(s)

    for s in out:
        if FESTIVE in s.parts:
            festive(s)
    return out


def festive(s):
    """Winter's layer: bells shaken on the offbeats and a falling bell arpeggio into each change of chord."""
    offbeats = (1, 3) if s.meter == 4 else (1, 2)
    s.add(FESTIVE, [(bar + o, 0.3, note("B4")) for bar in range(0, s.beats, s.meter) for o in offbeats], "jingle", 0.08, -0.35)
    for at, span, notes in s.chords:
        top = sorted(notes, reverse=True)[:3]
        s.add(FESTIVE, [(at + span - 1.5 + 0.5 * i, 1.5, n + 12) for i, n in enumerate(top)], "bell", 0.12, 0.4)


def _clack(fund, decay, bright, g=rng):
    t = _t(0.35)
    out = np.zeros_like(t)
    for ratio, amp in ((1.0, 1.0), (2.32, 0.5), (3.71, 0.25 * bright), (5.4, 0.1 * bright)):
        out += amp * np.exp(-t * decay * ratio**0.6) * np.sin(2 * np.pi * fund * ratio * t + g.uniform(0, 6.28))
    thud = np.exp(-t * 40) * np.sin(2 * np.pi * 95 * t)
    grit = _fft_lowpass(g.standard_normal(len(t)) * np.exp(-t * 90), 1800)
    return out * 0.5 + thud * 0.7 + grit * 0.15


def _rattle(seconds, count, low, g=rng):
    out = np.zeros(int(seconds * SR))
    times = np.sort(g.uniform(0, seconds - 0.35, count) ** 1.6 / seconds**0.6)
    for i, x in enumerate(times):
        c = _clack(g.uniform(380, 900) * low, g.uniform(25, 45), 0.4, g) * g.uniform(0.2, 1.0) * (1 - i / count) ** 0.8
        _add(out, c, int(x * SR))
    return out


# B, C#, E and F# stand in both motifs' keys, so stones laid in any order make a tune under the music.
STONE_NOTES = ("F#4", "B4", "C#5", "E5", "F#5")
WOOD_NOTES = ("B3", "C#4", "E4")


def effects():
    fx = {}
    for i, name in enumerate(STONE_NOTES):
        fx[f"stone{i}"] = _clack(hz(note(name)), 26, 0.6)
    for i in range(3):
        fx[f"settle{i}"] = _rattle(1.0, 9, 0.8)
    for i in range(2):
        fx[f"arch{i}"] = _rattle(1.2, 22, 1.0)
        fx[f"crumble{i}"] = _rattle(1.8, 40, 0.65)
    return {k: outdoors(_fft_lowpass(v, 3200), NEAR, 0.3) for k, v in fx.items()}


def meadow(seconds=48.0):
    """The one bed that turns with the head; `birds` and `night` are placed in the world or faded by the hour."""
    n = int(seconds * SR)
    t = np.arange(n) / SR
    out = np.zeros((n, 2))
    for c in range(2):
        brown = np.cumsum(rng.standard_normal(n))
        brown -= _fft_lowpass(brown, 8)
        gust = 0.55 + 0.45 * np.sin(2 * np.pi * t / seconds * 3 + c) * np.sin(2 * np.pi * t / seconds * 5 + 1.3 * c)
        wind = _fft_lowpass(brown, 600) * gust
        hiss = rng.standard_normal(n)
        rustle = _band(hiss, 700, 2600)
        out[:, c] = wind / np.std(wind) * 0.05 + rustle / np.std(rustle) * 0.008 * gust**2
    return _loop(out, 4.0)


def _loop(x, fade_seconds):
    fade = int(fade_seconds * SR)
    ramp = np.linspace(0, 1, fade)[:, None] if x.ndim == 2 else np.linspace(0, 1, fade)
    x[:fade] = x[:fade] * ramp + x[-fade:] * (1 - ramp)
    return x[:-fade]


# Their own generators, so changing one changes no other sound.
brng = np.random.default_rng(43)
nrng = np.random.default_rng(47)


def _bird():
    notes = []
    base = brng.uniform(1700, 2400)
    for _ in range(brng.integers(2, 5)):
        t = _t(brng.uniform(0.07, 0.14))
        f = base * (1 + 0.25 * np.sin(np.pi * t / t[-1])) * brng.uniform(0.9, 1.1)
        notes.append(np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * t / t[-1]) ** 2)
        notes.append(np.zeros(int(brng.uniform(0.04, 0.09) * SR)))
    return np.concatenate(notes)


def _hoot(f0):
    parts = []
    for seconds, gap, fall in ((0.38, 0.55, 0.04), (0.22, 0.12, 0.02), (0.75, 0.0, 0.08)):
        t = _t(seconds)
        f = f0 * (1 + fall * np.sin(np.pi * t / t[-1]) - fall * t / t[-1])
        ph = 2 * np.pi * np.cumsum(f) / SR
        env = np.sin(np.pi * t / t[-1]) ** 1.5
        parts.append((np.sin(ph) + 0.12 * np.sin(2 * ph)) * env)
        parts.append(np.zeros(int(gap * SR)))
    return _fft_lowpass(np.concatenate(parts), 1200)


def birds():
    calls = {}
    for i in range(8):
        phrase = []
        for _ in range(brng.integers(1, 4)):
            phrase += [_bird(), np.zeros(int(brng.uniform(0.15, 0.5) * SR))]
        calls[f"song{i}"] = outdoors(_fft_lowpass(np.concatenate(phrase), 3600), FAR, 0.45)
    for i in range(3):
        calls[f"hoot{i}"] = outdoors(_hoot(brng.uniform(330, 420)), FAR, 0.45)
    return calls


def night(seconds=40.0):
    """Crickets pitched low, about 2 kHz, and low-passed there, so nothing rings."""
    n = int(seconds * SR)
    t = np.arange(n) / SR
    out = np.zeros((n, 2))
    for _ in range(7):
        carrier = nrng.uniform(1800, 2300)
        tone = np.sin(2 * np.pi * carrier * t + nrng.uniform(0, 6.28))
        gate = np.zeros(n)
        period = nrng.uniform(0.7, 1.3)
        at = nrng.uniform(0, period)
        while at < seconds - 0.2:
            for k in range(nrng.integers(2, 5)):
                s = int((at + k * 0.034) * SR)
                w = int(0.018 * SR)
                gate[s : s + w] += np.sin(np.pi * np.arange(w) / w) ** 2
            at += period * nrng.uniform(0.9, 1.1)
        swell = 0.35 + 0.65 * np.sin(2 * np.pi * t / seconds * nrng.integers(1, 4) + nrng.uniform(0, 6.28)) ** 2
        out += _pan(tone * gate * swell, nrng.uniform(-0.9, 0.9))
    out = _fft_lowpass(out, 2000, 3)
    return _loop(out, 3.0)


# Its own generator, so adding water sounds changes no other sound.
wrng = np.random.default_rng(31)


def _bubble(f0, seconds, rise):
    t = _t(seconds)
    f = f0 * (1 + rise * t / seconds)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 6 / seconds) * np.sin(np.pi * np.minimum(t / 0.004, 0.5))


def _slosh(seconds, cutoff):
    t = _t(seconds)
    n = wrng.standard_normal(len(t))
    body = _band(n, 90, cutoff)
    swell = np.sin(np.pi * t / seconds) ** 2 * np.exp(-t * 1.2 / seconds)
    return body / np.std(body) * swell


def lapping(seconds=16.0):
    n = int(seconds * SR)
    out = np.zeros(n)
    at = 0.0
    while at < seconds - 1.6:
        w = _slosh(wrng.uniform(0.9, 1.6), wrng.uniform(500, 850)) * wrng.uniform(0.5, 1.0)
        start = int(at * SR)
        _add(out, w, start)
        if wrng.random() < 0.6:
            b = _bubble(wrng.uniform(280, 520), wrng.uniform(0.05, 0.1), 0.4) * wrng.uniform(0.1, 0.25)
            _add(out, b, start + int(wrng.uniform(0.3, 0.8) * SR))
        at += wrng.uniform(1.1, 2.3)
    return _fft_lowpass(_loop(out, 2.0), 1400)


lrng = np.random.default_rng(83)


def leaves(seconds=26.0):
    """Leaves in a light wind: a dry rustle that swells and falls back, never quite still."""
    n = int(seconds * SR)
    t = np.arange(n) / SR
    hiss = lrng.standard_normal(n)
    swell = np.zeros(n)
    for period, share in ((seconds / 3, 0.5), (seconds / 5, 0.3), (seconds / 11, 0.2)):
        swell += share * (0.5 + 0.5 * np.sin(2 * np.pi * t / period + lrng.uniform(0, 2 * np.pi)))
    # Each leaf a small tick of its own under the wash, more of them the harder it blows.
    ticks = np.zeros(n)
    for at in lrng.integers(0, n - 2000, int(seconds * 60)):
        if lrng.random() < swell[at] ** 1.5:
            long = int(lrng.uniform(0.006, 0.02) * SR)
            ticks[at:at + long] += np.exp(-np.linspace(0, 5, long)) * lrng.standard_normal(long) * lrng.uniform(0.2, 1.0)
    wash = _band(hiss, 350, 1900)
    ticks = _band(ticks, 500, 2400)
    out = wash / np.std(wash) * (0.12 + 0.88 * swell**2) + ticks / np.std(ticks) * 0.35
    return _fft_lowpass(_loop(out, 3.0), 2200)


def water():
    fx = {}
    for i in range(3):
        x = _slosh(0.5, 900) * 0.6
        for k in range(wrng.integers(2, 4)):
            b = _bubble(wrng.uniform(330, 640), wrng.uniform(0.04, 0.09), 0.5) * wrng.uniform(0.3, 0.7)
            _add(x, b, int(wrng.uniform(0.0, 0.2) * SR))
        fx[f"dip{i}"] = x
    for i in range(2):
        seconds = 2.4
        x = _slosh(seconds, 700) * 0.7
        for k in range(14):
            b = _bubble(wrng.uniform(220, 480), wrng.uniform(0.06, 0.14), 0.45) * wrng.uniform(0.15, 0.5)
            _add(x, b, int(wrng.uniform(0.05, seconds - 0.4) ** 1.3 / seconds**0.3 * SR))
        fx[f"fill{i}"] = x
    for i in range(3):
        seconds = 0.45
        x = _slosh(seconds, 600) * 0.15
        for k in range(wrng.integers(6, 10)):
            b = _bubble(wrng.uniform(420, 760), wrng.uniform(0.02, 0.045), 0.6) * wrng.uniform(0.2, 0.5)
            _add(x, b, int(wrng.uniform(0.0, 0.25) * SR))
        fx[f"plop{i}"] = x
    for i in range(4):
        seconds = 0.22
        x = _slosh(seconds, 500) * 0.25
        b = _bubble(wrng.uniform(260, 420), wrng.uniform(0.05, 0.08), 0.8) * 0.8
        _add(x, b, int(wrng.uniform(0.01, 0.04) * SR))
        fx[f"nibble{i}"] = x
    return {k: _fft_lowpass(v, 1800) for k, v in fx.items()}


# Its own generator too, for the sounds game/src/cues.gd plays, nothing bright above the low kHz.
crng = np.random.default_rng(59)


def _band(x, lo, hi):
    return _fft_lowpass(x, hi) - _fft_lowpass(x, lo)


def _convolve(x, ir):
    n = len(x) + len(ir)
    size = 1 << (n - 1).bit_length()
    return np.fft.irfft(np.fft.rfft(x, size, axis=0) * np.fft.rfft(ir, size, axis=0), size, axis=0)[: len(x)]


def _body(modes, seconds):
    """`modes` as (Hz, decay per second, level)."""
    t = _t(seconds)
    return sum(a * np.exp(-t * d) * np.sin(2 * np.pi * f * t + crng.uniform(0, 6.28)) for f, d, a in modes)


def _knock(fund, seconds=0.25, decay=38.0):
    t = _t(seconds)
    out = _body([(fund, decay, 1.0), (fund * 2.57, decay * 1.6, 0.35), (fund * 4.1, decay * 2.4, 0.12)], seconds)
    thud = np.exp(-t * 55) * np.sin(2 * np.pi * fund * 0.38 * t)
    return (out + 0.6 * thud) * (1 - np.exp(-t / 0.0015))


def _knocks(seconds, first, second, gap):
    out = np.zeros(int(seconds * SR))
    _add(out, first, 0)
    _add(out, second, int(gap * SR))
    return out


def _grains(seconds, count, length, lo, hi, shape=1.0):
    out = np.zeros(int(seconds * SR))
    for _ in range(count):
        g = _band(crng.standard_normal(int(length * SR)), lo, hi) * np.hanning(int(length * SR)) * crng.uniform(0.3, 1.0)
        _add(out, g, int(crng.uniform(0, 1) ** shape * (seconds - length) * SR))
    return out


def _creak(seconds, f0, rise):
    out = np.zeros(int(seconds * SR))
    at = 0.0
    while at < seconds - 0.01:
        k = at / seconds
        period = 1.0 / (f0 * (1 + rise * k) * crng.uniform(0.94, 1.06))
        out[int(at * SR)] += crng.uniform(0.6, 1.0) * np.sin(np.pi * min(k * 4, 1)) * (1 - 0.5 * k)
        at += period
    body = _body([(crng.uniform(230, 270), 30, 1.0), (crng.uniform(470, 530), 45, 0.6), (crng.uniform(880, 960), 70, 0.3),
                  (crng.uniform(1350, 1500), 110, 0.12)], 0.25)
    x = _convolve(out, body)
    return x * np.sin(np.pi * np.minimum(_t(seconds) / seconds, 1.0)) ** 0.6


def _notes(midis, gap):
    out = np.zeros(int((gap * (len(midis) - 1) + 1.2) * SR))
    for i, m in enumerate(midis):
        n = pluck(m, 0.25, 1.0, crng)[: int(1.2 * SR)]
        _add(out, n, int(i * gap * SR))
    return out


def _grunt(seconds, f0, fall):
    t = _t(seconds)
    f = f0 * (1 - fall * t / seconds)
    phase = np.cumsum(f) / SR
    buzz = sum(np.sin(2 * np.pi * k * phase) / k**1.4 for k in range(1, 16))
    breath = _band(crng.standard_normal(len(t)), 300, 1500) * 0.15
    x = buzz + breath
    voice = sum(a * _band(x, c * 0.8, c * 1.25) for c, a in ((480, 1.0), (1050, 0.45)))
    env = np.clip(t / 0.03, 0, 1) * np.exp(-t * 3.5) * np.sin(np.pi * np.minimum(t / seconds, 1.0)) ** 0.3
    return voice * env


def _thud(fund):
    """Its weight sits in the low hundreds of Hz, where a headset's speakers still carry it."""
    t = _t(0.8)
    drop = 1 - 0.2 * np.minimum(t / 0.25, 1)
    thump = sum(a * np.exp(-t * d) * np.sin(2 * np.pi * fund * r * t * drop + crng.uniform(0, 6.28))
                for r, d, a in ((1.0, 12, 1.0), (2.1, 20, 0.8), (3.3, 30, 0.45), (4.6, 42, 0.2)))
    earth = _band(crng.standard_normal(len(t)), 90, 600) * np.exp(-t * 22) * 1.4
    x = thump + earth + np.concatenate([np.zeros(int(0.05 * SR)), _rattle(0.75, 6, 0.55, crng)])[: len(t)] * 0.3
    return x * (1 - np.exp(-t / 0.002))


def _whoosh(seconds, centre):
    """No edges, so plays overlapping every fifth of a second blend into one stream."""
    n = int(seconds * SR)
    env = np.sin(np.pi * np.arange(n) / n) ** 2
    lo = _band(crng.standard_normal(n), centre * 0.4, centre * 1.2)
    hi = _band(crng.standard_normal(n), centre, centre * 3.0)
    return lo * env + hi * env**2 * 0.6


# Actions struck in the garden; the rest are the hand's own, heard close and dry, or too dense for a tail.
OUTDOORS = ("lift", "wood", "soil", "thud", "sweep", "flutter")


def actions():
    fx = {}
    for i in range(3):
        fx[f"bow{i}"] = _creak(0.42, crng.uniform(55, 70), crng.uniform(0.25, 0.45))
    for i in range(2):
        lift = _rattle(0.6, 6, 0.6, crng) * 0.5
        _add(lift, np.exp(-_t(0.3) * 18) * np.sin(2 * np.pi * 72 * _t(0.3)) * 0.8, 0)
        fx[f"lift{i}"] = lift
    for i in range(4):
        fx[f"scrape{i}"] = _grains(0.22, 14, 0.025, 100, 650) * np.hanning(int(0.22 * SR))
    for i in range(3):
        fx[f"wood{i}"] = _knock(hz(note(WOOD_NOTES[i])))
    for i in range(3):
        fx[f"tock{i}"] = _knock(crng.uniform(520, 600), 0.15, 60.0) * 0.8
    for i in range(4):
        fx[f"rustle{i}"] = _grains(0.3, 22, 0.02, 280, 900, 0.8)
    for i in range(4):
        x = np.zeros(int(0.25 * SR))
        for k in range(10):
            c = _clack(crng.uniform(450, 750), crng.uniform(60, 90), 0.2, crng)[: int(0.06 * SR)] * crng.uniform(0.1, 0.5)
            _add(x, c, int(crng.uniform(0, 0.18) * SR))
        fx[f"gravel{i}"] = x + _grains(0.25, 10, 0.02, 150, 800) * 0.5
    for i in range(3):
        t = _t(0.35)
        thump = np.exp(-t * 16) * np.sin(2 * np.pi * crng.uniform(65, 85) * t * (1 - 0.3 * t))
        fx[f"soil{i}"] = thump + _fft_lowpass(crng.standard_normal(len(t)) * np.exp(-t * 22), 600) * 0.4
    sweep = _band(crng.standard_normal(int(2.6 * SR)), 80, 900) * np.sin(np.pi * _t(2.6) / 2.6) ** 2
    _add(sweep, _rattle(1.7, 26, 0.55, crng) * 0.5, int(0.9 * SR))
    fx["sweep0"] = sweep
    for i, m in enumerate((59, 63, 66)):
        fx[f"pick{i}"] = _notes([m], 0.0)
    fx["undo0"] = _notes([66, 59], 0.11)
    fx["redo0"] = _notes([59, 66], 0.11)
    fx["hello0"] = _notes([59, 63, 66], 0.12)
    fx["bye0"] = _notes([66, 63, 59], 0.12)
    for i in range(2):
        n = int(0.4 * SR)
        crackle = (crng.random(n) < 0.004) * crng.uniform(0.3, 1.0, n)
        crackle = _convolve(crackle, np.exp(-_t(0.004) * 900))
        tear = _band(crng.standard_normal(n), 220, 900) * (0.3 + crackle * 4) * np.linspace(1, 0.3, n)
        fx[f"tear{i}"] = tear * (1 - np.exp(-_t(0.4) / 0.01))
    for i in range(2):
        fx[f"shutter{i}"] = _knocks(0.25, _knock(crng.uniform(380, 420), 0.1, 80.0), _knock(crng.uniform(300, 330), 0.12, 70.0) * 0.7, 0.07)
    for i in range(3):
        fx[f"scatter{i}"] = _grains(0.4, 18, 0.008, 320, 880, 1.6) + _band(crng.standard_normal(int(0.4 * SR)), 150, 600) * np.exp(-_t(0.4) * 9) * 0.3
    for i in range(3):
        x = np.zeros(int(0.75 * SR))
        rate = crng.uniform(12, 16)
        for k in range(8):
            f = _band(crng.standard_normal(int(0.045 * SR)), 180, 800) * np.hanning(int(0.045 * SR)) * (1 - k / 9)
            _add(x, f, int(k / rate * SR))
        fx[f"flutter{i}"] = x
    for i, (f0, fall) in enumerate(((140, 0.3), (120, 0.25))):
        fx[f"grunt{i}"] = _grunt(0.32, f0, fall)
    for i in range(3):
        fx[f"thud{i}"] = _thud(crng.uniform(70, 85))
    for i in range(3):
        fx[f"whoosh{i}"] = _whoosh(0.5, crng.uniform(170, 230))
    for i in range(3):
        n = int(0.32 * SR)
        swish = _band(crng.standard_normal(n), 200, 850) * np.sin(np.pi * _t(0.32) / 0.32) ** 3
        fx[f"page{i}"] = swish + _grains(0.32, 6, 0.012, 250, 750, 0.7) * 0.3
    for name, (a, b) in (("roll0", (440, 560)), ("cut0", (560, 440))):
        fx[name] = _knocks(0.22, _knock(a, 0.1, 80.0), _knock(b, 0.1, 80.0) * 0.8, 0.08)
    dark = {k: _fft_lowpass(v, 1650, 4) for k, v in fx.items()}
    return {k: outdoors(v, NEAR, 0.3) if k.rstrip("0123456789") in OUTDOORS else v for k, v in dark.items()}


def write_ogg(path, x, quality=3):
    x = np.asarray(x)
    pcm = (np.clip(x, -1, 1) * 32767).astype("<i2")
    channels = 1 if x.ndim == 1 else x.shape[1]
    with tempfile.NamedTemporaryFile(suffix=".raw") as raw:
        raw.write(pcm.tobytes())
        raw.flush()
        subprocess.run(["oggenc", "-Q", "-r", "-B", "16", "-C", str(channels), "-R", str(SR), "-q", str(quality),
                        "-o", str(path), raw.name], check=True)


def main():
    music = ROOT / "music"
    music.mkdir(parents=True, exist_ok=True)
    manifest = []
    for i, s in enumerate(sections()):
        stems = s.render()
        mix = sum(stems.values())
        gain = 10 ** (-19 / 20) / np.sqrt((mix**2).mean())
        peak = np.abs(mix).max() * gain
        if peak > 0.9:
            gain *= 0.9 / peak
        name = f"{i:02d}-{s.name}"
        for stem, x in stems.items():
            write_ogg(music / f"{name}.{stem}.ogg", _fft_lowpass(x * gain, 6000))
        manifest.append({"name": name, "season": s.season, "bpm": s.bpm, "beats": s.beats, "stems": list(stems)})
        print(f"music: {name} {s.beats * 60 / s.bpm:.1f} s at {s.bpm} bpm")
    (ROOT / "music.json").write_text(json.dumps(manifest, indent=1) + "\n")
    write_ogg(ROOT / "meadow.ogg", meadow(), 2)
    for folder, sounds, peak in ((ROOT / "fx", effects, 0.8), (ROOT / "fx", water, 0.6), (ROOT / "fx", actions, 0.7),
                                 (ROOT / "birds", birds, 0.7)):
        folder.mkdir(exist_ok=True)
        for name, x in sounds().items():
            write_ogg(folder / f"{name}.ogg", x / np.abs(x).max() * peak)
    for name, sound, peak in (("night", night, 0.5), ("lap", lapping, 0.6), ("leaves", leaves, 0.6)):
        x = sound()
        write_ogg(ROOT / f"{name}.ogg", x / np.abs(x).max() * peak, 2)
    print(f"audio: {ROOT}")


if __name__ == "__main__":
    main()
