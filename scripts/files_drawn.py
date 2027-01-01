#!/usr/bin/env python3
"""files_drawn.py RECORD [--base RECORD]: judges an avatar bench record (perf/*/avatar-c*/) by the files it draws. Exits 1 if

  - a file is held out with no way of it named, or one not measured, or though a way of it fits the headroom the record names;
  - it is held out by what it took off the view, where that is no proof: another player's file is judged there only by the main
    thread's time, which it takes anywhere, and past DEAR times the GPU's headroom;
  - the main thread's time on a CPU is past its line, or not recorded, in a phase that draws a file;
  - a phase has more late frames than --base's, or one of its phases is missing. Neither count takes in the stretch while
    files arrive, which is printed beside it."""
import argparse
import json
import sys
from pathlib import Path

DEAR = 3.0  # Quality.People.DEAR
MAIN = 0.875  # Quality.People.MAIN
SLACK = 0.25  # Quality.People.SLACK


def figures(record: dict) -> list[tuple]:
    """(phase, figure, whether it is drawn from its file)"""
    return [(name, a, not a["way"].startswith("as a built-in")) for name, phase in record["phases"].items()
            for a in phase.get("avatars", []) if a["file"]]


def refuses(way: list, own: bool) -> bool:
    _, gpu_ms, cpu_ms, gpu_room, cpu_room, where = way
    if where == "unmeasured":
        return False
    if where == "off the view" and not own:
        gpu_ms /= DEAR
    return gpu_ms > gpu_room or cpu_ms > cpu_room - (0 if own else SLACK)


def said(way: list) -> str:
    name, gpu_ms, cpu_ms, gpu_room, cpu_room, where = way
    return f"{name or 'whole'} {gpu_ms} ms of {gpu_room} GPU, {cpu_ms} of {cpu_room} main thread, {where}"


def judge(record: dict, base: dict | None) -> list[str]:
    faults = []
    shown = figures(record)
    if not shown:
        faults.append("the record holds no file")
    for phase, a, drawn in shown:
        name = a["file"] + (" (own)" if a["own"] else "")
        print(f"{phase:16} {name}: {'from its file' if drawn else 'held out'}")
        for way in a.get("held_out", []):
            print(f"{'':18}{said(way)}")
        if drawn:
            continue
        if not a.get("held_out"):
            faults.append(f"{phase}: {name} is held out and the record names no price")
        faults += [f"{phase}: {name} is held out though it may fit: {said(way)}" for way in a.get("held_out", []) if not refuses(way, a["own"])]
    line = record["budget_gpu_ms"] * MAIN
    for name, phase in record["phases"].items():
        on_cpu = phase.get("on_cpu_ms")
        if any(at == name and drawn for at, _, drawn in shown) and (on_cpu is None or on_cpu > line):
            faults.append(f"{name}: with a file drawn the main thread takes {on_cpu or 'no recorded'} ms, its line at {line:.2f}")
    if base is not None:
        now, then = (sum(drawn for _, _, drawn in figures(r)) for r in (record, base))
        print(f"drawn from their files: {now}, {then} in the base")
        print(f"late frames while files arrive: {record.get('arrival', {}).get('late', 'not recorded')}, "
              f"{base.get('arrival', {}).get('late', 'not recorded')} in the base")
        if missing := base["phases"].keys() - record["phases"].keys():
            faults.append(f"no phase {', '.join(sorted(missing))}")
        now, then = (sum(phase["late"] for phase in r["phases"].values()) for r in (record, base))
        print(f"late frames in the phases: {now}, {then} in the base")
        if now > then:
            faults.append(f"{now} late frames in the phases, {then} in the base")
    return faults


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("record", type=Path)
    parser.add_argument("--base", type=Path)
    args = parser.parse_args()
    faults = judge(json.loads(args.record.read_text()), json.loads(args.base.read_text()) if args.base else None)
    print("\n".join(faults) if faults else "holds")
    sys.exit(bool(faults))


if __name__ == "__main__":
    main()
