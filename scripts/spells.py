#!/usr/bin/env python3
"""spells.py METRICS.json|RECORD.json...: every fall of the quality ladder in a run, and what held its steps down (Quality.Spell).
A step is down for the seconds since it was taken or, if later, since the view last read past the line with it back for a second;
by the prices its own frames gave or, marked "about", the low one it is climbed back to by; a step with neither counts from when
it was taken. Those still down at the run's end count
as they stood at its last whole second. Exits 1 if a step was down for over LIMIT_S."""
import json
import sys
from pathlib import Path

LIMIT_S = 10.0  # Quality.Governor.RECOVERY_SECONDS


def spells(seconds: list[dict]) -> list[dict]:
    """Each fall once, as the last second that held it says, `at_s` into the run."""
    last = {}
    for second in seconds:
        for spell in second.get("spells", []):
            first = last.get(spell["id"], {"at_s": round(second["t"] - spell["seconds"], 1)})
            last[spell["id"]] = {"at_s": first["at_s"], **spell, "label": second["label"]}
    return list(last.values())


def late(spell: dict) -> list[str]:
    return [step for step, waited in spell["waited_s"].items() if waited > LIMIT_S]


def said(spell: dict) -> str:
    about = [str(step) for step in spell["reckoned"]]
    steps = ", ".join(f"{step}: {waited:.1f} s" + (f" at {'about ' * (step in about)}{spell['reads_ms'][step]:.1f} ms" if spell["reads_ms"][step] >= 0 else "")
                      for step, waited in sorted(spell["waited_s"].items(), key=lambda kv: -int(kv[0])))
    held = ", ".join(f"{s:.1f} {by}" for by, s in sorted(spell["held_s"].items(), key=lambda kv: -kv[1]))
    end = f"down still, steps {', '.join(map(str, spell['down']))}" if spell["down"] else "back"
    return (f"{spell['at_s']:7.1f} s  step {spell['from']} to {spell['lowest']}, {spell['why']}: {end} after {spell['seconds']:.1f} s"
            + (" LATE" if late(spell) else "") + f"\n{'':11}waited, step by step: {steps}\n{'':11}held by: {held}")


def report(found: list[dict]) -> str:
    over = sum(map(bool, map(late, found)))
    no_room = sum(spell["seconds"] > LIMIT_S and not late(spell) for spell in found)
    return "\n".join([*map(said, found), f"{len(found)} falls of the ladder, {over} with a step down over {LIMIT_S:.0f} s",
                      *([f"{no_room} more lasted that long in all, each step with no room or taken again meanwhile"] if no_room else [])])


def main() -> None:
    failed = False
    for path in sys.argv[1:]:
        run = json.loads(Path(path).read_text())
        found = spells(run["seconds"]) if "seconds" in run else run.get("spells")
        if found is None:
            sys.exit(f"{path}: recorded before falls were")
        print(f"{path}\n{report(found)}")
        failed |= any(map(late, found))
    sys.exit(failed)


if __name__ == "__main__":
    main()
