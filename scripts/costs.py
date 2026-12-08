#!/usr/bin/env python3
"""costs.py OUT_DIR..., from `CAIRNFOLD_SCENE=demo/costs.json scripts/bench.sh OUT_DIR ...`: a candidate COSTS line.

Given several runs it prints each run's line, then each unit's median over them: one run's units swing by a third.

A phase's cost is its median GPU time (VrApi's App=, at Budget.fit_step) over the bare meadow's, or ON's phase's, from
the same view; a view below the refresh rate is left out, its GPU time not the scene's. A unit takes the most any view
gives it, so the bound holds from every view; grass and flowers are also packed into the 1.8 m disc a garden can paint
beside the eye. Masonry's far rate is fitted from the air, its near excess (`<unit>_near`, Budget.Near) standing.
Wildlife numbers are capped however much is built, so the WILD phases' animals, each phase's counted whole even where
two bring the same kind, are charged once to the base: the dearest view of the bare meadow or of the meadow with its own
plants, measured whole since they spread wider than any phase packs them. The governor's viewport timer is no fit: on
a Quest 2 it reads about 1 ms of timewarp in some runs and not others (docs/design.md, "Bench repeatability on the
Quest 2"); the base carries the timewarp so the room holds."""
import json
import os
import re
import sys

if len(sys.argv) > 2:
    import statistics
    import subprocess
    fits = []
    for run in sys.argv[1:]:
        lines = subprocess.run([sys.executable, __file__, run], check=True, capture_output=True, text=True).stdout.splitlines()[:2]
        print(f"{run}: {lines[0]}; {lines[1]}")
        fits.append({k: v for k, v in (kv.split(": ") for kv in ", ".join(lines).split(", "))})
    def median(k: str, first: str) -> str:
        try:
            return str(round(statistics.median(float(f[k]) for f in fits if k in f), 3))
        except ValueError:
            return first
    print(", ".join(f"{k}: {median(k, v)}" for k, v in fits[0].items()))
    sys.exit(0)
out = sys.argv[1]
# (phase, the unit it fits over what earlier rows fitted of its others, the views it fits from)
FAR, NEAR = ("aerial",), ("ground",)
ORDER = [("grass", "grass", None), ("sweep/grass-dense", "grass", None), ("flowers", "flower", None), ("sweep/flowers-dense", "flower", None),
         ("trees", "tree", None), ("bushes", "bush", None),
         ("walls-r10", "wall_m2", FAR), ("walls-r15", "wall_m2", FAR), ("walls-r20", "wall_m2", FAR),
         ("walls-r10", "wall_m2_near", NEAR), ("walls-r15", "wall_m2_near", NEAR), ("walls-r20", "wall_m2_near", NEAR),
         ("plaster", "plaster_m2", FAR), ("plaster", "plaster_m2_near", NEAR), ("fences", "fence_m2", FAR), ("fences", "fence_m2_near", NEAR),
         ("ponds", "pond_m2", None), ("village", "roof_m2", FAR), ("hamlet", "roof_m2", FAR), ("village", "roof_m2_near", NEAR),
         ("hamlet", "roof_m2_near", NEAR), ("thatch", "thatch_m2", FAR),
         ("thatch", "thatch_m2_near", NEAR), ("hamlet", None, None), ("lanterns", "fitting", None), ("meadow", None, None),
         ("hills", None, None), ("stone", None, None), ("easels", "easel", None), ("boulders", "boulder", None)]
# Fitted over the phase it is built on, so its unit is not charged the error of prices fitted on other layouts.
ON = {"lanterns": "walls-r10", "thatch": "village"}
WILD = ["flowers-wild", "trees-wild", "fences-wild", "ponds-wild"]

units = {}
# fill_flora is no build command, so its plants' units come from the flora field of the line.
log = next(p for p in ("godot.log", "logcat.txt") if os.path.exists(os.path.join(out, p)))
for line in open(os.path.join(out, log), errors="replace"):
    m = re.search(r"budget: (\S+) units (\{.*?\}) ms .* flora (\{.*?\})", line)
    if m:
        units[m.group(1)] = json.loads(m.group(3)) or json.loads(m.group(2))

d = json.load(open(os.path.join(out, "metrics.json")))
record = json.load(open(os.path.join(out, "record.json")))["phases"]
gpu = {name: p["gpu_ms"] for name, p in record.items() if "gpu_ms" in p}
phases = {}
for s in d["seconds"]:
    if s["label"] in gpu:
        phases.setdefault(s["label"], []).append(s)
mid = lambda xs: sorted(xs)[len(xs) // 2]
halved = {name for name, secs in phases.items() if mid([s["frames"] for s in secs[1:] or secs]) < round(d["info"]["refresh_hz"]) - 1}

views = [name.split("/")[1] for name in gpu if name.startswith("base/")]
base = {v: gpu[f"base/{v}"] for v in views}
cost = {}


def extras(phase, unit, only=None, rates=None):
    """Yields (ms over the base or ON's phase less what is fitted of units other than `unit`, units) per view."""
    have = units[phase]
    under = ON.get(phase)
    if under is not None:
        have = {k: have.get(k, 0.0) - units[under].get(k, 0.0) for k in {*have, *units[under]}}
    for v in views:
        name, ref = f"{phase}/{v}", f"{under}/{v}" if under else f"base/{v}"
        if only is not None and v not in only:
            continue
        for n in (name, ref):
            if n in halved:
                print(f"{n}: below the refresh rate, {name} left out", file=sys.stderr)
        if name not in gpu or ref not in gpu or name in halved or ref in halved:
            continue
        extra = gpu[name] - gpu[ref] - sum(have[k] * (cost if rates is None else rates).get(k, 0.0) for k in have if k != unit) / 1000.0
        print(f"{name:20} {gpu[name]:6.2f} ms, {extra:+6.2f} ms over {ref} and what is fitted, units {have}", file=sys.stderr)
        yield extra, have


for phase, unit, only in ORDER:
    for extra, have in extras(phase, unit, only):
        if unit is not None and have.get(unit, 0.0) > 0.0:
            cost[unit] = max(cost.get(unit, 0.0), extra * 1000.0 / have[unit])
missing = [unit for _, unit, _ in ORDER if unit is not None and unit not in cost]
if missing:
    sys.exit(f"costs: no view measured {', '.join(missing)}; nothing written")
# Water costs by the pixels it covers, so the filled bowl bounds any garden's; over the meadow with its plants, since
# the lake drowns those it covers.
lake = [gpu[f"lake/{v}"] - gpu[f"meadow/{v}"] for v in ("aerial", "ground", "shore")
        if f"lake/{v}" in gpu and f"meadow/{v}" in gpu and f"lake/{v}" not in halved and f"meadow/{v}" not in halved]
if not lake:
    sys.exit("costs: no view measured the lake; nothing written")
print(f"lake over the meadow: {', '.join(f'{x:+.2f}' for x in lake)} ms", file=sys.stderr)
water = max(lake)
wild = sum(max([extra for extra, _ in extras(phase, None)] + [0.0]) for phase in WILD)
meadow = [gpu[f"meadow/{v}"] for v in views if f"meadow/{v}" in gpu and f"meadow/{v}" not in halved]
# A view at eye level fills with masonry long before the masonry runs out. A kind's cap on its near excess (`<kind>_view`)
# is the dearest eye-level view, over the bare meadow and the far rates, of a phase where it is at least a quarter of
# what stands near.
MASONRY = ["wall_m2", "plaster_m2", "fence_m2", "roof_m2", "thatch_m2"]
view = {k: 0.0 for k in MASONRY}
for phase in dict.fromkeys(p for p, _, _ in ORDER):
    have = units.get(phase, {})
    near = sum(have.get(k + "_near", 0.0) for k in MASONRY)
    name = f"{phase}/ground"
    if near <= 0.0 or name not in gpu or name in halved:
        continue
    over = gpu[name] - base["ground"] - sum(have[k] * cost.get(k, 0.0) for k in have if not k.endswith("_near")) / 1000.0
    kinds = [k for k in MASONRY if have.get(k + "_near", 0.0) >= near * 0.25]
    print(f"{name:20} {over:+6.2f} ms at eye level over the meadow and the far rates, for {kinds}", file=sys.stderr)
    for k in kinds:
        view[k] = max(view[k], over)
line = {**{k: round(v, 3) for k, v in cost.items()}, **{k.removesuffix("_m2") + "_view": round(v * 1000.0, 3) for k, v in view.items()}, "water": round(water * 1000.0, 3), "timber": "TIMBER_US", "arch": "ARCH_US", "moss": "MOSS_US"}
print(", ".join(f'"{k}": {v}' for k, v in line.items()))
timewarp = max([record[name].get("timewarp_ms", 0.0) for name in record if name.startswith(("base/", "meadow/")) and name not in halved] + [0.0])
base_ms = max([*base.values(), *meadow]) + wild + timewarp
# At eye level a tree or bush costs what the standing views alone read (Budget.EYE); masonry keeps its far rate there,
# and its near excess the caps above. Painted grass and flowers are dearest beside the eye, water was fitted at the shore,
# and the rest keep their own benches' prices, so they keep COSTS.
STANDING = ("tree", "bush")
eye = {k: v for k, v in cost.items() if k.endswith("_near") or k in MASONRY}
fitted = set()
for phase, unit, only in ORDER:
    if unit is None or only is not None:
        continue
    for extra, have in extras(phase, unit, ("ground", "near"), eye):
        if have.get(unit, 0.0) > 0.0:
            rate = max(extra * 1000.0 / have[unit], 0.0)
            eye[unit] = max(eye[unit], rate) if unit in fitted else rate
            fitted.add(unit)
print(", ".join(f'"eye_{k}": {round(eye[k], 3)}' for k in STANDING if k in fitted))
print(f"base {base_ms:.2f} ms, {timewarp:.2f} of it the compositor's timewarp, against the {d['info']['budget']['gpu_ms']:.2f} ms line (Budget.line_ms()); CAPACITY_MS is the line less "
      f"this base less what demo/meadow-flora.json reads the meadow's trees and bushes to cost")
