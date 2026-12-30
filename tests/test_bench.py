import contextlib
import io
import json
import os
import re
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

SCRIPTS = Path(__file__).resolve().parents[1] / "scripts"
REPORT = (SCRIPTS / "bench.sh").read_text().split('python3 - "$out" "$device" "$record" "$players" <<\'PY\'', 1)[1].split("\n", 1)[1].rsplit("\nPY", 1)[0]
SCENE = (SCRIPTS / "bench.sh").read_text().split('> "$out/stress.json" <<\'PY\'\n', 1)[1].split("\nPY", 1)[0]
sys.path.insert(0, str(SCRIPTS))
import trend  # noqa: E402


def report(out, device):
    return subprocess.run([sys.executable, "-c", REPORT, str(out), device, str(out / "record.json"), "1"], capture_output=True, text=True,
                          env={**os.environ, "PYTHONPATH": str(SCRIPTS)})


def bench(out, device, gpu_ms, seconds, stress="[]"):
    (out / "metrics.json").write_text(json.dumps({"info": {"budget": {"gpu_ms": gpu_ms, "refresh_hz": 72}}, "seconds": seconds}))
    (out / "stress.json").write_text(stress)
    return report(out, device)


class BenchmarkRendering(unittest.TestCase):
    def test_failed_rendering_cannot_pass_the_frame_budget(self):
        with tempfile.TemporaryDirectory(dir=".") as folder:
            out = Path(folder)
            seconds = [{"label": "drag", "p50": 13.89, "p99": 13.89, "late": 0, "draws": 100, "prims": 1000}]
            for log in ["logcat.txt", "godot.log"]:
                with self.subTest(log=log):
                    path = out / log
                    path.write_text('ERROR: When supplying a custom region, it must be contained within the framebuffer rectangle\n')
                    result = bench(out, "desktop", 11.111, seconds)
                    self.assertNotEqual(result.returncode, 0)
                    self.assertIn("invalid framebuffer region; rendering failed", result.stderr)
                    path.unlink()
            result = report(out, "desktop")
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn("drag", result.stdout)

    def test_a_quest_game_crash_is_named_a_crash(self):
        game = '17923700{s}.000  6423  6467 I godot   : {text}\n'
        vrapi = '17923700{s}.000  {pid}  6717 I VrApi   : FPS=72/72,Prd=40ms,App=10.00ms,GPU%=0.5\n'
        ran = (game.format(s=20, text="xr: session at 72.0 Hz")
               + vrapi.format(s=21, pid=6423) + vrapi.format(s=22, pid=6423))
        crashed = ran + ('1792370023.000  6423  6467 F libc    : Fatal signal 11 (SIGSEGV), code 1 (SEGV_MAPERR), '
                         'fault addr 0x10 in tid 6467 (VkThread), pid 6423 (pbot.nestbisect)\n') + vrapi.format(s=24, pid=5664)
        logs = {
            "crash": (crashed, "the game crashed in its last recorded phase paths/stroke: Fatal signal 11 (SIGSEGV)"),
            "death": (ran + vrapi.format(s=24, pid=5664), "the game died during paths/stroke before its script ended"),
        }
        with tempfile.TemporaryDirectory(dir=".") as folder:
            out = Path(folder)
            (out / "metrics.json").write_text(json.dumps({
                "info": {"budget": {"gpu_ms": 11.111, "refresh_hz": 72}},
                "seconds": [{"label": "-" if s == 20 else "paths/stroke", "unix": 1792370000 + s, "p50": 13.89, "p99": 13.89,
                             "late": 0, "draws": 100, "prims": 1000} for s in range(20, 26)],
            }))
            (out / "stress.json").write_text("[]")
            for name, (log, message) in logs.items():
                with self.subTest(log=name):
                    (out / "logcat.txt").write_text(log)
                    result = report(out, "quest")
                    self.assertNotEqual(result.returncode, 0)
                    self.assertIn(message, result.stderr)
            for name, log in {"clean": ran + game.format(s=25, text="driver: done"),
                              "shell after quit": ran + game.format(s=25, text="driver: done") + vrapi.format(s=27, pid=5664),
                              "shell through": ran + "".join(vrapi.format(s=s, pid=5664) for s in range(21, 26)) + game.format(s=25, text="driver: done")}.items():
                with self.subTest(log=name):
                    (out / "logcat.txt").write_text(log)
                    result = report(out, "quest")
                    self.assertEqual(result.returncode, 0, result.stderr)
                    self.assertIn("paths/stroke", result.stdout)

    def test_a_crash_names_the_step_it_was_in(self):
        game = '17923700{s}.000  6423  6467 I godot   : {text}\n'
        vrapi = '17923700{s}.000  6423  6717 I VrApi   : FPS=72/72,Prd=40ms,App=10.00ms,GPU%=0.5\n'
        log = (game.format(s=20, text="xr: session at 72.0 Hz") + vrapi.format(s=21) + vrapi.format(s=22)
               + game.format(s=23, text='driver: { "op": "figures", "file": "bench/guest.vrm" }')
               + '1792370024.000  6423  6467 F libc    : Fatal signal 11 (SIGSEGV), code 1 (SEGV_MAPERR), fault addr 0x170 in tid 6467 (VkThread)\n')
        with tempfile.TemporaryDirectory(dir=".") as folder:
            out = Path(folder)
            (out / "metrics.json").write_text(json.dumps({
                "info": {"budget": {"gpu_ms": 11.111, "refresh_hz": 72}},
                "seconds": [{"label": "sweep/built-in/away" if s < 23 else "-", "unix": 1792370000 + s, "p50": 13.89, "p99": 13.89,
                             "late": 0, "draws": 100, "prims": 1000} for s in range(20, 26)],
            }))
            (out / "stress.json").write_text("[]")
            (out / "logcat.txt").write_text(log)
            result = report(out, "quest")
            self.assertNotEqual(result.returncode, 0)
            self.assertIn('the game crashed in its step { "op": "figures", "file": "bench/guest.vrm" }, its last recorded phase sweep/built-in/away: Fatal signal 11', result.stderr)

    def test_a_foreign_runtime_line_costs_only_the_seconds_it_shares(self):
        """The shell prints one runtime line in the first second of a phase: the seconds of both phases it overlaps
        leave them, the rest measure, and the record names the process."""
        game = '{t:.3f}  6423  6467 I godot   : {text}\n'
        vrapi = '{t:.3f}  {pid}  6717 I VrApi   : FPS=72/72,Prd=40ms,App={ms:.2f}ms,GPU%=0.5,TW=1.00ms\n'
        base = 1792370000.4
        labels = {s: "-" if s in (20, 30) else "settle" if s < 24 else "aim" for s in range(20, 31)}
        hit = (23, 24)
        log = (game.format(t=base + 20, text="xr: session at 72.0 Hz")
               + "".join(vrapi.format(t=base + s - 0.2, pid=6423, ms=30.0 if s in hit else 10.0) for s in range(21, 30))
               + vrapi.format(t=base + 23.5, pid=1795, ms=13.5) + game.format(t=base + 30, text="driver: done")
               + vrapi.format(t=base + 31, pid=1795, ms=13.5))
        with tempfile.TemporaryDirectory(dir=".") as folder:
            out = Path(folder)
            (out / "metrics.json").write_text(json.dumps({
                "info": {"budget": {"gpu_ms": 11.111, "refresh_hz": 72}},
                "seconds": [{"label": labels[s], "unix": base + s, "p50": 13.89, "p99": 40.0 if s in hit else 20.0 if s == 25 else 13.89,
                             "late": 9 if s in hit else 0, "draws": 100, "prims": 1000} for s in range(20, 31)],
            }))
            (out / "stress.json").write_text("[]")
            (out / "logcat.txt").write_text(log)
            result = report(out, "quest")
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertIn("pid 1795 rendered, 1 s left out", result.stdout)
            phases = json.loads((out / "record.json").read_text())["phases"]
            for name, p99 in (("settle", 13.89), ("aim", 20.0)):
                with self.subTest(phase=name):
                    phase = phases[name]
                    self.assertEqual((phase["gpu_ms"], phase["timewarp_ms"], phase["late"], phase["p99"]), (10.0, 1.0, 0, p99))
                    self.assertEqual(phase["foreign"], {"pids": ["1795"], "dropped_s": 1})

    def test_a_phase_with_only_foreign_seconds_past_its_first_keeps_them_and_never_its_first(self):
        """The first second takes the phase's edits, so it is never what is left; and the game's own line before its
        first godot line, which logcat can drop, names no other process."""
        game = '17923700{s}.000  6423  6467 I godot   : {text}\n'
        vrapi = '17923700{s}.500  {pid}  6717 I VrApi   : FPS=72/72,Prd=40ms,App=10.00ms,GPU%=0.5,TW=1.00ms\n'
        seconds = [{"label": "-" if s in (22, 25) else "edit", "unix": 1792370000 + s, "p50": 200.0 if s == 23 else 13.0, "p99": 200.0 if s == 23 else 13.0,
                    "late": 50 if s == 23 else 0, "draws": 100, "prims": 1000} for s in (22, 23, 24, 25)]
        logs = {
            "foreign": (vrapi.format(s=22, pid=6423) + game.format(s=23, text="xr: session at 72.0 Hz") + vrapi.format(s=23, pid=6423)
                        + vrapi.format(s=24, pid=1795) + game.format(s=26, text="driver: done"),
                        {"pids": ["1795"], "dropped_s": 0}),
            "own line": (vrapi.format(s=22, pid=6423) + game.format(s=23, text="xr: session at 72.0 Hz") + vrapi.format(s=23, pid=6423)
                         + game.format(s=26, text="driver: done"), None),
        }
        with tempfile.TemporaryDirectory(dir=".") as folder:
            out = Path(folder)
            (out / "stress.json").write_text("[]")
            (out / "metrics.json").write_text(json.dumps({"info": {"budget": {"gpu_ms": 11.111, "refresh_hz": 72}}, "seconds": seconds}))
            for name, (log, foreign) in logs.items():
                with self.subTest(log=name):
                    (out / "logcat.txt").write_text(log)
                    result = report(out, "quest")
                    self.assertEqual(result.returncode, 0, result.stderr)
                    phase = json.loads((out / "record.json").read_text())["phases"]["edit"]
                    self.assertEqual((phase["p99"], phase.get("foreign")), (13.0, foreign))

    def test_seconds_drawn_with_pipelines_compiling_leave_a_phases_gpu_time_unless_they_are_all_it_has(self):
        """After a cold start a meadow left 29 draws out for pipelines still compiling, at 3.7 ms of GPU against 8.3
        once they landed: those seconds leave the phase's GPU time, and a phase with no other is drawn incomplete,
        given no budget verdict. Their frames still count in the phase's late frames, p99 and worst second."""
        game = '17923700{s}.000  6423  6467 I godot   : {text}\n'
        vrapi = '17923700{s}.500  6423  6717 I VrApi   : FPS=72/72,Prd=40ms,App={ms:.2f}ms,GPU%=0.5,TW=1.00ms\n'
        labels = {20: "-", 21: "mixed", 22: "mixed", 23: "mixed", 24: "mixed", 25: "-", 26: "cold", 27: "cold", 28: "-"}
        skipped = {22: 29, 23: 29, 26: 29, 27: 29}
        seconds = [{"label": labels[s], "unix": 1792370000 + s + 1, "p50": 13.9, "p99": 40.0 if s == 22 else 13.9,
                    "late": 3 if s in skipped else 0, "draws": 100, "prims": 1000, "skipped": skipped.get(s, 0)} for s in labels]
        log = (game.format(s=20, text="xr: session at 72.0 Hz")
               + "".join(vrapi.format(s=s, ms=12.0 if s in skipped else 8.3) for s in labels)
               + game.format(s=29, text="driver: done"))
        with tempfile.TemporaryDirectory(dir=".") as folder:
            out = Path(folder)
            (out / "logcat.txt").write_text(log)
            result = bench(out, "quest", 11.111, seconds)
            self.assertEqual(result.returncode, 0, result.stderr)
            phases = json.loads((out / "record.json").read_text())["phases"]
            mixed, cold = phases["mixed"], phases["cold"]
            self.assertEqual((mixed["gpu_ms"], mixed.get("incomplete"), mixed["late"], mixed["p99"], mixed["worst"]["late"]),
                             (8.3, None, 6, 40.0, 3))
            self.assertEqual((cold["gpu_ms"], cold.get("incomplete"), cold["late"]), (12.0, True, 6))
            self.assertIn(" incomplete", next(line for line in result.stdout.splitlines() if line.startswith("cold")))
            self.assertNotIn("over budget", result.stdout)

    def test_a_phases_stalls_are_kept_in_its_record(self):
        stall = {"ms": 412.5, "tags": ["build"], "main_ms": {"scripts": 400.1}, "compiled": [0, 2], "notes": [{"what": "wipe", "ms": 390.0}]}
        with tempfile.TemporaryDirectory(dir=".") as folder:
            out = Path(folder)
            result = bench(out, "desktop", 12.5, [{"label": "wipe/village", "p50": 13.89, "p99": 13.89, "late": 1, "draws": 100, "prims": 1000,
                             **({"stalls": [stall]} if i == 0 else {})} for i in range(3)])
            self.assertEqual(result.returncode, 0, result.stderr)
            phase = json.loads((out / "record.json").read_text())["phases"]["wipe/village"]
            self.assertEqual(phase["stalls"], [{"ms": 412.5, "notes": [{"what": "wipe", "ms": 390.0}], "compiled": [0, 2]}])

    def test_a_phase_whose_head_left_its_view_fails_the_run_and_is_marked_in_its_record(self):
        second = {"p50": 13.89, "p99": 13.89, "late": 0, "draws": 100, "prims": 1000}
        with tempfile.TemporaryDirectory(dir=".") as folder:
            out = Path(folder)
            perf = out / "perf" / "run.json"
            (out / "metrics.json").write_text(json.dumps({"info": {"budget": {"gpu_ms": 11.111, "refresh_hz": 72}}, "seconds": [
                *({"label": "one", "view_off_m": 0.002, **second} for _ in range(3)),
                *({"label": "grass", "view_off_m": 4.13 if i else 0.0, **second} for i in range(3))]}))
            (out / "stress.json").write_text("[]")
            result = subprocess.run([sys.executable, "-c", REPORT, str(out), "desktop", str(perf), "1"], capture_output=True, text=True,
                                    env={**os.environ, "PYTHONPATH": str(SCRIPTS)})
            self.assertEqual(result.returncode, 1)
            self.assertIn("head stood off the scene's view in grass (4.13 m)", result.stderr)
            self.assertIn("INVALID", next(line for line in result.stdout.splitlines() if line.startswith("grass")))
            phases = json.loads((out / "record.json").read_text())["phases"]
            self.assertEqual(phases["grass"]["view_off_m"], 4.13)
            self.assertNotIn("view_off_m", phases["one"])
            self.assertFalse(perf.parent.exists())

    def test_a_phase_is_pinned_only_when_every_second_held_one_step(self):
        cases = {"held": ([6, 6, 6], [True] * 3, True), "governed once": ([6, 6, 6], [True, True, False], False),
                 "re-pinned": ([6, 6, 14], [True] * 3, False), "unrecorded": ([6, 6, 6], [None] * 3, None)}
        for case, (steps, pins, pinned) in cases.items():
            with self.subTest(case=case), tempfile.TemporaryDirectory(dir=".") as folder:
                out = Path(folder)
                result = bench(out, "desktop", 12.5, [{"label": "camera", "p50": 13.89, "p99": 13.89, "late": 0, "draws": 100, "prims": 1000,
                                 "step": step, **({} if pin is None else {"pinned": pin})}
                                for step, pin in zip([6] + steps, [pins[0]] + pins)])
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual(json.loads((out / "record.json").read_text())["phases"]["camera"].get("pinned"), pinned)

    def test_only_a_marked_phase_past_the_build_budget_goes_unheld(self):
        """A phase over the line fails unless the scene marks its label past_budget and its garden is past the
        build budget: an unmarked feature on a dense garden is held, and a mark exempts no garden a player can build."""
        labels = {21: ("feature", 2.0), 22: ("feature", 2.0), 23: ("pricing", 2.0), 24: ("pricing", 2.0), 25: ("buildable", 0.5), 26: ("buildable", 0.5)}
        game = '17923700{s}.000  6423  6467 I godot   : {text}\n'
        vrapi = '17923700{s}.000  6423  6717 I VrApi   : FPS=72/72,Prd=40ms,App=15.00ms,GPU%=0.5\n'
        with tempfile.TemporaryDirectory(dir=".") as folder:
            out = Path(folder)
            (out / "logcat.txt").write_text(game.format(s=20, text="xr: session at 72.0 Hz") + "".join(vrapi.format(s=s) for s in labels)
                                            + game.format(s=27, text="driver: done"))
            result = bench(out, "quest", 11.111,
                           [{"label": labels.get(s, ("-", 0.0))[0], "fill": labels.get(s, ("-", 0.0))[1], "unix": 1792370000 + s,
                             "p50": 13.89, "p99": 13.89, "late": 0, "draws": 100, "prims": 1000} for s in range(20, 28)],
                           json.dumps([{"op": "label", "name": "pricing", "past_budget": True},
                                       {"op": "label", "name": "buildable", "past_budget": True},
                                       {"op": "label", "name": "feature"}]))
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("over budget: feature, buildable", result.stdout)
            self.assertIn("past the build budget (2.00)", result.stdout)

    def test_pair_layer_pairs_each_phase_bench_lets_past_and_bench_judges_each_pair_as_its_phase(self):
        scene = [{"op": "label", "name": "sweep/arches"}, {"op": "wait", "seconds": 1},
                 {"op": "label", "name": "buildable", "past_budget": True}, {"op": "wait", "seconds": 1},
                 {"op": "label", "name": "feature"}, {"op": "wait", "seconds": 1}, {"op": "label", "name": "-"}]
        with tempfile.TemporaryDirectory(dir=".") as folder:
            out = Path(folder)
            (out / "scene.json").write_text(json.dumps(scene))
            paired = subprocess.run([sys.executable, str(SCRIPTS / "pair_layer.py"), str(out / "scene.json"), "masonry"],
                                    capture_output=True, text=True, check=True).stdout
            pairs = [s["name"] for s in json.loads(paired) if s["op"] == "label" and s["name"].startswith("pair/")]
            self.assertEqual(sorted({p.rsplit("/", 2)[0] for p in pairs}), ["pair/buildable", "pair/sweep/arches"])
            names = ["pair/sweep/arches/none/1", "pair/sweep/arches/1masonry/1", "pair/buildable/none/1", "pair/buildable/1masonry/1"]
            game = '17923700{s}.000  6423  6467 I godot   : {text}\n'
            vrapi = '17923700{s}.000  6423  6717 I VrApi   : FPS=72/72,Prd=40ms,App=15.00ms,GPU%=0.5\n'
            labels = {21 + 2 * i + k: name for i, name in enumerate(names) for k in (0, 1)}
            (out / "logcat.txt").write_text(game.format(s=20, text="xr: session at 72.0 Hz") + "".join(vrapi.format(s=s) for s in labels)
                                            + game.format(s=29, text="driver: done"))
            result = bench(out, "quest", 11.111,
                           [{"label": labels.get(s, "-"), "fill": 0.5, "unix": 1792370000 + s,
                             "p50": 13.89, "p99": 13.89, "late": 0, "draws": 100, "prims": 1000} for s in range(20, 30)], paired)
            self.assertIn("over budget: pair/buildable/none/1, pair/buildable/1masonry/1\n", result.stdout)

    def test_a_phase_keeps_the_charges_of_its_fullest_second(self):
        with tempfile.TemporaryDirectory(dir=".") as folder:
            out = Path(folder)
            result = bench(out, "desktop", 12.5, [{"label": "village", "p50": 13.89, "p99": 13.89, "late": 0, "draws": 100, "prims": 1000,
                             "fill": f, "charges": {"wall_m2": f}} for f in (0.5, 2.0, 1.0)])
            self.assertEqual(result.returncode, 0, result.stderr)
            phase = json.loads((out / "record.json").read_text())["phases"]["village"]
            self.assertEqual((phase["fill"], phase["charges_ms"]), (2.0, {"wall_m2": 2.0}))

    def test_a_phases_peak_memory_is_kept_in_its_record(self):
        with tempfile.TemporaryDirectory(dir=".") as folder:
            out = Path(folder)
            result = bench(out, "desktop", 12.5, [{"label": "figures", "p50": 13.89, "p99": 13.89, "late": 0, "draws": 100, "prims": 1000,
                             "mem_mb": {"textures": 100.0 + i, "buffers": 50.0 - i, "video": 300.0}} for i in range(3)])
            self.assertEqual(result.returncode, 0, result.stderr)
            phase = json.loads((out / "record.json").read_text())["phases"]["figures"]
            self.assertEqual(phase["mem_mb"], {"textures": 102.0, "buffers": 49.0, "video": 300.0})


    def test_a_frame_phase_keeps_the_game_and_every_other_process_on_the_gpu_a_frame(self):
        with tempfile.TemporaryDirectory(dir=".") as folder:
            out = Path(folder)
            (out / "metrics.json").write_text(json.dumps({"info": {"xr": True, "budget": {"gpu_ms": 13.889, "refresh_hz": 72}}, "seconds": [
                {"label": "hold", "p50": 13.89, "p99": 13.89, "late": 0, "draws": 100, "prims": 1000, "frames": 72, "refresh_hz": 72,
                 "gpu_ms": 720.0, "gpu_cycles_per_busy_us": mhz, "others_gpu_ms": {"vrcompositor": 72.0 * ms, **({"eyetracking": 7.2} if eye else {})}}
                for mhz, ms, eye in [(100, 9, True), (900, 1, False), (300, 2, True), (900, 3, False)]]}))
            (out / "stress.json").write_text("[]")
            result = report(out, "frame")
            self.assertEqual(result.returncode, 0, result.stderr)
            phase = json.loads((out / "record.json").read_text())["phases"]["hold"]
            self.assertEqual((phase["gpu_ms"], phase["gpu_cycles_per_busy_us"], phase["others_gpu_ms"]),
                             (10.0, 900, {"eyetracking": 0.0, "vrcompositor": 2.0}))
            self.assertRegex(result.stdout, r"hold .* 10\.00 +900 +- +2\.10")


    def test_only_a_deck_judges_nothing_until_steam_has_settled(self):
        demo = SCRIPTS.parent / "demo/stress.json"
        steps = json.loads(demo.read_text())
        for device in ["--deck", "--pc", "--android", ""]:
            with self.subTest(device=device):
                made = json.loads(subprocess.run([sys.executable, "-c", SCENE, str(demo), "1", device], capture_output=True, text=True, check=True).stdout)
                settling = [{"op": "label", "name": "-"}, {"op": "wait", "seconds": 45}] if device == "--deck" else []
                self.assertEqual(made, settling + steps)

    def test_a_deck_phase_holds_by_its_longest_frame_past_its_first_second(self):
        def second(frames, longest):
            return {"p50": 16.7, "p99": min(longest, 24.3), "max": longest, "late": 0, "draws": 100, "prims": 1000, "frames": frames, "gpu_ms": 6.0 * frames}
        phases = {"counted": [second(60, 17.0), second(59, 19.4), second(61, 18.0)],
                  "dropped": [second(60, 17.0), second(59, 45.1), second(60, 17.9)],
                  "loading": [second(40, 218.6), second(60, 17.5), second(61, 17.8)]}
        with tempfile.TemporaryDirectory(dir=".") as folder:
            out = Path(folder)
            (out / "metrics.json").write_text(json.dumps({"info": {"flat": True, "budget": {"gpu_ms": 11.1, "refresh_hz": 72, "flat_hz": 60}},
                                                          "seconds": [{"label": k, **s} for k, v in phases.items() for s in v]}))
            (out / "stress.json").write_text("[]")
            result = report(out, "deck")
            self.assertEqual(result.returncode, 1, result.stderr)
            self.assertRegex(result.stdout, r"counted .* 19\.40 holds")
            self.assertRegex(result.stdout, r"dropped .* 45\.10 OVER")
            self.assertRegex(result.stdout, r"loading .* 17\.80 holds")
            self.assertEqual(json.loads((out / "record.json").read_text())["phases"]["dropped"]["longest_ms"], 45.1)

    def test_a_crowd_holds_by_its_longest_frame_from_the_first_file_worn_to_the_last_phase(self):
        def second(label, longest, stalls=()):
            return {"t": 1.0, "label": label, "p50": 16.7, "p99": 17.0, "max": longest, "late": 0, "draws": 1, "prims": 1, "viewport_gpu_ms": 4.0,
                    **({"stalls": [{"ms": ms, "main_ms": {"draw": ms}, "notes": [], "compiled": [0, 0]} for ms in stalls]} if stalls else {})}
        before, after = [second("-", 5000.0, [5000.0])], [second("-", 400.0)]
        for name, (arriving, between, longest) in {"held": (99.0, 60.0, 99.0), "past as they arrive": (300.0, 60.0, 300.0), "past between phases": (60.0, 101.0, 101.0)}.items():
            with self.subTest(name), tempfile.TemporaryDirectory(dir=".") as folder:
                out = Path(folder)
                seconds = [*before, second("crowd/built-in", 17.0), *before, second("crowd/arriving", arriving, [arriving, 55.0]), second("crowd/facing", 17.0), second("crowd/facing", 17.0),
                           second("-", between, [between]), second("crowd/away", 17.0), second("crowd/away", 17.0), *after]
                (out / "metrics.json").write_text(json.dumps({"info": {"flat": True, "budget": {"gpu_ms": 11, "refresh_hz": 72, "flat_hz": 60, "arrival_ms": 100}}, "seconds": seconds}))
                (out / "stress.json").write_text(json.dumps([{"op": "label", "name": "crowd/arriving", "arriving": True}]))
                result = report(out, "pc")
                self.assertEqual(result.returncode, int(longest > 100), result.stderr)
                record = json.loads((out / "record.json").read_text())
                self.assertEqual((record["arrival"]["seconds"], record["arrival"]["longest_ms"]), (6, longest))
                self.assertEqual([s["ms"] for s in record["arrival"]["stalls"]], [longest] if longest > 100 else [])
                self.assertEqual(list(record["phases"]), ["crowd/built-in", "crowd/facing", "crowd/away"])
                (out / "stress.json").write_text(json.dumps([{"op": "label", "name": "crowd/coming", "arriving": True}]))
                self.assertIn("no second of crowd/coming", report(out, "pc").stderr)

    def test_a_pc_phase_holds_by_its_longest_frame_and_keeps_how_each_avatar_was_drawn(self):
        drawn = [{"file": name, "own": False, "way": "the file whole", "core_ms": ms} for name, ms in (("a1", 0.3), ("/x/corpus-2.glb", 5.0))]
        drawn.append({"file": "/x/corpus-3.glb", "own": False, "way": "as a built-in body", "core_ms": 0.1, "held_out": [["", 2.0, 3.5, 4.0, 1.5, "in the scene"], ["#plain", 1.0, 3.4, 4.0, 1.5, "off the view"]]})
        second = {"label": "corpus/1", "p50": 16.7, "p99": 16.8, "max": 16.8, "late": 0, "draws": 1, "prims": 1, "viewport_gpu_ms": 4.0, "context": {"avatars": drawn}}
        for longest, code in [(16.8, 0), (33.4, 1)]:
            with self.subTest(longest=longest), tempfile.TemporaryDirectory(dir=".") as folder:
                out = Path(folder)
                (out / "metrics.json").write_text(json.dumps({"info": {"flat": True, "budget": {"gpu_ms": 11, "refresh_hz": 72, "flat_hz": 60}},
                                                              "seconds": [second, {**second, "context": {"avatars": drawn[::-1]}}, {**second, "max": longest}]}))
                (out / "corpus.sha256").write_text("a1  corpus-1.glb\n")
                (out / "stress.json").write_text("[]")
                result = report(out, "pc")
                self.assertEqual(result.returncode, code, result.stderr)
                self.assertIn("2 of 3 from their files", result.stdout)
                self.assertIn("corpus-3.glb whole 2.0 ms of 4.0 GPU, 3.5 of 1.5 main thread, in the scene", result.stdout)
                self.assertIn("corpus-3.glb #plain 1.0 ms of 4.0 GPU, 3.4 of 1.5 main thread, off the view", result.stdout)
                phase = json.loads((out / "record.json").read_text())["phases"]["corpus/1"]
                self.assertEqual(([(a["file"], a["core_ms"]) for a in phase["avatars"]], phase["gpu_ms"], phase["longest_ms"]),
                                 ([("corpus-1.glb", 0.3), ("corpus-2.glb", 5.0), ("corpus-3.glb", 0.1)], 4.0, longest))

    def test_the_corpus_scene_stands_each_file_alone_in_number_order(self):
        with tempfile.TemporaryDirectory(dir=".") as folder:
            for n in (10, 2):
                (Path(folder) / f"corpus-{n}.glb").touch()
            (Path(folder) / "other.glb").touch()
            steps = json.loads(subprocess.run([sys.executable, SCRIPTS / "corpus_scene.py", folder], check=True, capture_output=True, text=True).stdout)
            self.assertEqual([s["file"] for s in steps if s["op"] == "figures" and s["spots"]], ["corpus:corpus-2.glb", "corpus:corpus-10.glb"])
            self.assertEqual([s["name"] for s in steps if s["op"] == "label" and s["name"] != "-"],
                             ["corpus/none-before", "corpus/2", "corpus/10", "corpus/none-after"])

    def test_a_recording_beside_a_corpus_file_is_drawn_after_its_phase(self):
        with tempfile.TemporaryDirectory(dir=".") as folder:
            for n in (1, 2):
                (Path(folder) / f"corpus-{n}.glb").write_bytes(b"")
            (Path(folder) / "recording-2").mkdir()
            steps = json.loads(subprocess.run([sys.executable, SCRIPTS / "corpus_scene.py", folder], capture_output=True, text=True).stdout)
            drawn = [i for i, s in enumerate(steps) if s["op"] == "reference"]
            self.assertEqual([steps[i]["recording"] for i in drawn], ["corpus:recording-2"])
            self.assertEqual([s["file"] for s in steps[:drawn[0]] if s["op"] == "figures"], ["corpus:corpus-1.glb", "corpus:corpus-2.glb"])

    def test_the_corpus_crowd_wears_the_heaviest_files_a_player_each(self):
        with tempfile.TemporaryDirectory(dir=".") as folder:
            for n, size in ((1, 5), (2, 30), (3, 20)):
                (Path(folder) / f"corpus-{n}.glb").write_bytes(bytes(size))
            crowd = lambda players: subprocess.run([sys.executable, SCRIPTS / "corpus_scene.py", folder, players, SCRIPTS.parent / "demo" / "full.json"],
                                                   capture_output=True, text=True)
            steps = json.loads(crowd("2").stdout)
            self.assertEqual([s.get("file", s.get("files")) for s in steps if s["op"] in ("wear", "others_wear")], ["corpus:corpus-2.glb", ["corpus:corpus-3.glb"]])
            self.assertEqual(steps[next(i for i, s in enumerate(steps) if s["op"] == "wear") - 1], {"op": "label", "name": "crowd/arriving", "arriving": True})
            self.assertIn("village", [s["op"] for s in steps])
            self.assertNotEqual(crowd("4").returncode, 0)

    def test_a_deck_game_out_of_flat_mode_measures_nothing(self):
        with tempfile.TemporaryDirectory(dir=".") as folder:
            out = Path(folder)
            (out / "metrics.json").write_text(json.dumps({"info": {"budget": {"gpu_ms": 11.1, "refresh_hz": 72, "flat_hz": 60}},
                                                          "seconds": [{"label": "hold", "p50": 16.7, "p99": 17.0, "late": 0, "draws": 1, "prims": 1, "frames": 60}]}))
            (out / "stress.json").write_text("[]")
            result = report(out, "deck")
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("did not come up in flat mode", result.stderr)

class Costs(unittest.TestCase):
    def test_each_unit_costs_what_a_bench_measured_it_to(self):
        cost = {"grass": 0.5, "flower": 0.8, "tree": 30, "bush": 10, "wall_m2": 4, "wall_m2_near": 6, "plaster_m2": 2, "plaster_m2_near": 3,
                "fence_m2": 1.5, "fence_m2_near": 2.5, "pond_m2": 7, "roof_m2": 5, "roof_m2_near": 8, "thatch_m2": 3, "thatch_m2_near": 4,
                "fitting": 20, "easel": 50, "boulder": 40}
        walls = {"wall_m2": 100, "wall_m2_near": 100}
        village = {"roof_m2": 300, "roof_m2_near": 300}
        built = {"base": {}, "grass": {"grass": 1000}, "sweep/grass-dense": {"grass": 4000}, "flowers": {"flower": 500},
                 "sweep/flowers-dense": {"flower": 2000}, "trees": {"tree": 10}, "bushes": {"bush": 20}, "walls-r10": walls,
                 "walls-r15": {"wall_m2": 150, "wall_m2_near": 150}, "walls-r20": {"wall_m2": 200, "wall_m2_near": 200},
                 "plaster": {"plaster_m2": 60, "plaster_m2_near": 60}, "fences": {"fence_m2": 40, "fence_m2_near": 40}, "ponds": {"pond_m2": 50},
                 "village": village, "hamlet": {"roof_m2": 150, "roof_m2_near": 150}, "thatch": {**village, "thatch_m2": 80, "thatch_m2_near": 80},
                 "lanterns": {**walls, "fitting": 12}, "meadow": {}, "hills": {}, "stone": {}, "easels": {"easel": 4}, "boulders": {"boulder": 6},
                 "lake": {}, "flowers-wild": {}, "trees-wild": {}, "fences-wild": {}, "ponds-wild": {}}
        over = {"meadow": 0.3, "lake": 0.7, "flowers-wild": 0.2, "trees-wild": 0.2, "fences-wild": 0.2, "ponds-wild": 0.2}
        line = re.search(r'print\("(budget: [^"]*)"', (SCRIPTS.parent / "game/src/driver.gd").read_text()).group(1)
        phases = {}
        for phase, units in built.items():
            for view, base in (("aerial", 6.0), ("ground", 7.0)):
                seen = sum(n * cost[k] for k, n in units.items() if view == "ground" or not k.endswith("_near"))
                phases[f"{phase}/{view}"] = {"gpu_ms": base + over.get(phase, 0.0) + seen / 1000.0}
        phases["base/aerial"]["timewarp_ms"] = 0.5
        with tempfile.TemporaryDirectory() as out:
            (Path(out) / "godot.log").write_text("".join(line % (p, json.dumps(u, separators=(",", ":")), 0.0, 0.0, "{}") + "\n" for p, u in built.items()))
            (Path(out) / "record.json").write_text(json.dumps({"phases": phases}))
            (Path(out) / "metrics.json").write_text(json.dumps({"info": {"refresh_hz": 72.0, "budget": {"gpu_ms": 13.0}},
                                                                "seconds": [{"label": name, "frames": 72} for name in phases]}))
            run = subprocess.run([sys.executable, str(SCRIPTS / "costs.py"), out], capture_output=True, text=True)
        self.assertEqual(run.returncode, 0, run.stderr)
        printed, eye, base = run.stdout.splitlines()
        fitted = {k: float(v) for k, v in re.findall(r'"(\w+)": ([\d.]+)', printed)}
        # A view full of each kind: the dearest eye-level excess over the far rates where it is a quarter of what stands
        # near; the thatch is under a quarter of the re-thatched village's.
        views = {"wall_view": 1200.0, "plaster_view": 180.0, "fence_view": 100.0, "roof_view": 2720.0, "thatch_view": 0.0}
        self.assertEqual(fitted, {**{k: float(v) for k, v in cost.items()}, **views, "water": 400.0})
        standing = {k: float(v) for k, v in re.findall(r'"eye_(\w+)": ([\d.]+)', eye)}
        self.assertEqual(standing, {"tree": 30.0, "bush": 10.0})
        self.assertIn('"timber": TIMBER_US', printed)
        self.assertTrue(base.startswith("base 8.60 ms, 0.50 of it the compositor's timewarp, against the 13.00 ms line"), base)


class Trend(unittest.TestCase):
    def record(self, folder, name, phases, **more):
        (folder / name).write_text(json.dumps({"budget_gpu_ms": 12.5, **more, "phases": phases}))

    def test_the_latest_run_is_the_newest_timestamp_and_other_files_are_no_runs(self):
        with tempfile.TemporaryDirectory(dir=".") as folder:
            out = Path(folder)
            self.record(out, "20261023T140141Z-d334474.json", {"village/aerial": {"p50": 280.0, "gpu_ms": 271.4}})
            self.record(out, "20261021T140221Z-fe69646.json", {"village/aerial": {"p50": 33.0, "gpu_ms": 31.4}})
            self.record(out, "audio-lifetime-control.json", {"village/aerial": {"p50": 75.0, "gpu_ms": 71.0}})
            (out / "foveation.json").write_text(json.dumps({"runs": []}))
            self.assertEqual([name for name, _ in trend.runs(out)], ["20261021T140221Z-fe69646", "20261023T140141Z-d334474"])
            self.assertEqual(trend.report("quest-2", "stress", out), ["village/aerial"])

    def test_a_rise_stays_one_when_rerun_and_other_player_counts_are_no_base(self):
        with tempfile.TemporaryDirectory(dir=".") as folder:
            out = Path(folder)
            for day in range(1, 4):
                self.record(out, f"2026100{day}T000000Z-aaaaaaa.json", {"a": {"gpu_ms": 30.0}})
            self.record(out, "20261005T000000Z-ccccccc.json", {"a": {"gpu_ms": 90.0}}, players=8)
            self.record(out, "20261006T000000Z-bbbbbbb.json", {"a": {"gpu_ms": 40.0}})
            self.assertEqual(trend.report("rig", "scene", out), ["a"])
            self.record(out, "20261007T000000Z-bbbbbbb.json", {"a": {"gpu_ms": 40.0}})
            self.assertEqual(trend.report("rig", "scene", out), ["a"])
            self.record(out, "20261008T000000Z-ddddddd.json", {"a": {"gpu_ms": 100.0}}, players=8)
            self.assertEqual(trend.report("rig", "scene", out), [])

    def test_only_a_gpu_rise_past_the_noise_fails(self):
        cases = {
            "steady": ({"gpu_ms": 30.0}, {"gpu_ms": 36.0}, []),
            "light": ({"gpu_ms": 4.0}, {"gpu_ms": 5.9}, []),
            "risen": ({"gpu_ms": 30.0}, {"gpu_ms": 40.0}, ["a"]),
            "desktop": ({"p50": 10.0}, {"p50": 20.0}, []),
        }
        for case, (before, latest, risen) in cases.items():
            with self.subTest(case=case), tempfile.TemporaryDirectory(dir=".") as folder:
                out = Path(folder)
                self.record(out, "20261022T000000Z-aaaaaaa.json", {"a": before})
                self.record(out, "20261023T000000Z-bbbbbbb.json", {"a": latest})
                self.assertEqual(trend.report("rig", "scene", out), risen)

    def test_a_scene_edited_before_a_phase_is_named_beside_its_rise(self):
        """A phase draws what every step before it left standing."""
        grove = lambda at: json.dumps([
            {"op": "held_cost", "seconds": 6}, {"op": "label", "name": "meadow"}, {"op": "wait", "seconds": 6}, {"op": "label", "name": "-"},
            {"op": "fill_flora", "at": at}, {"op": "label", "name": "village"}, {"op": "wait", "seconds": 6},
            {"op": "label", "name": "-"}, {"op": "expression", "label": "expressions/open", "seconds": 6}])
        second = {"p50": 13.89, "p99": 13.89, "late": 0, "draws": 100, "prims": 1000}
        phases = []
        for at in ([0, 0], [48, -12]):
            with tempfile.TemporaryDirectory(dir=".") as folder:
                out = Path(folder)
                names = ("held/walls", "meadow", "village", "expressions/open")
                result = bench(out, "desktop", 11.111, [{"label": name, **second} for name in names], grove(at))
                self.assertEqual(result.returncode, 0, result.stderr)
                phases.append(json.loads((out / "record.json").read_text())["phases"])
        self.assertEqual([p for p in names if phases[0][p]["scene"] != phases[1][p]["scene"]], ["village", "expressions/open"])
        cost = lambda scene, ms: {"p50": ms, "gpu_ms": ms, "step": 5, "pinned": True, **scene}
        kept, moved = ({"scene": p["village"]["scene"]} for p in phases)
        unknown = " rose, over runs not known to play this scene"
        for before, latest, said in (([(moved, 10.0)] * 2, moved, " rose"), ([(kept, 10.0)] * 2, moved, unknown),
                                     ([({}, 10.0)] * 2, {}, unknown), ([(kept, 10.0)] * 3 + [(moved, 50.0)], moved, unknown),
                                     ([(kept, 10.0)] * 3 + [(moved, 48.0)] * 2, moved, ""),
                                     ([(moved, 10.0)] * 2 + [(kept, 50.0)] * 3, moved, " rose")):
            with self.subTest(before=before, latest=latest), tempfile.TemporaryDirectory(dir=".") as folder:
                out = Path(folder)
                for day, (scene, ms) in enumerate(before, 1):
                    self.record(out, f"2026102{day}T000000Z-aaaaaaa.json", {"village": cost(scene, ms)})
                self.record(out, "20261029T000000Z-bbbbbbb.json", {"village": cost(latest, 50.0)})
                with contextlib.redirect_stdout(io.StringIO()) as printed:
                    self.assertEqual(trend.report("rig", "scene", out), ["village"] if said else [])
                self.assertRegex(printed.getvalue().splitlines()[-1], rf"\d{said}$")
        for before, found, said in ((kept, ([], [("village", "reached by different scenes")]), "refused"), (moved, (["village"], []), "slower"),
                                    ({}, (["village"], []), "slower, the scene of one unknown")):
            with self.subTest(pair=before), contextlib.redirect_stdout(io.StringIO()) as printed:
                self.assertEqual(trend.pair({"phases": {"village": cost(before, 10.0)}}, {"phases": {"village": cost(moved, 50.0)}}), found)
                self.assertTrue(printed.getvalue().splitlines()[-1].endswith(" " + said), printed.getvalue())

    def test_a_governed_pair_is_refused(self):
        """The Frame tour gov-tip5, whose governor fell to the bottom step at r20/ground, against gov-main at steps 7 to
        10: from r20/ground on every phase read faster by its median alone, and r20/ground hid a second at half rate."""
        tour = Path(__file__).resolve().parent / "governed-tour"
        records = {}
        with tempfile.TemporaryDirectory(dir=".") as folder:
            for name in ["gov-main", "gov-tip5"]:
                out = Path(folder) / name
                out.mkdir()
                (out / "metrics.json").write_text((tour / f"{name}.json").read_text())
                (out / "stress.json").write_text("[]")
                result = report(out, "frame")
                self.assertEqual(result.returncode, 0, result.stderr)
                records[name] = json.loads((out / "record.json").read_text())
        self.assertEqual(records["gov-tip5"]["phases"]["r20/ground"]["worst"], {"late": 32, "p50": 27.52, "p99": 33.564})
        shared = [p for p in records["gov-tip5"]["phases"] if p in records["gov-main"]["phases"]]
        later = shared[shared.index("r20/ground"):]
        self.assertEqual(len(later), 48)

        def verdicts(control, candidate):
            with contextlib.redirect_stdout(io.StringIO()) as printed:
                trend.pair(control, candidate)
            rows = {line.split()[0]: line for line in printed.getvalue().splitlines()}
            return [rows[p].rsplit(maxsplit=1)[-1] for p in later], rows

        self.assertFalse(any("pinned" in row for row in records["gov-tip5"]["phases"].values()))
        pinned = lambda step: [{**r, "phases": {p: {**row, "step": step(row), "pinned": True}
                                                for p, row in r["phases"].items()}}
                               for r in (records["gov-main"], records["gov-tip5"])]
        self.assertEqual(verdicts(*pinned(lambda row: 0))[0].count("faster"), 45)
        said, rows = verdicts(*pinned(lambda row: row.get("step", 0)))
        self.assertEqual(said, ["refused"] * 48)
        said, rows = verdicts(records["gov-main"], records["gov-tip5"])
        self.assertEqual(said, ["refused"] * 48)
        self.assertIn(" 32 late p50  27.5 p99  33.6 refused", rows["r20/ground"])
        with tempfile.TemporaryDirectory(dir=".") as folder:
            paths = []
            for name in ("gov-main", "gov-tip5"):
                (Path(folder) / f"{name}.json").write_text(json.dumps(records[name]))
                paths.append(str(Path(folder) / f"{name}.json"))
            with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()) as said:
                self.assertEqual(trend.main(["--pair", *paths]), 1)
        step = lambda name: records[name]["phases"]["r20/ground"]["step"]
        self.assertIn(f"refused r20/ground, not pinned at one step: control unrecorded pin at step {step('gov-main')}, "
                      f"candidate unrecorded pin at step {step('gov-tip5')}", said.getvalue())

    def test_a_phase_drawn_incomplete_is_no_base_and_no_side_of_a_pair(self):
        whole = {"gpu_ms": 8.3, "p50": 13.9, "step": 4, "pinned": True}
        cold = {**whole, "gpu_ms": 3.7, "incomplete": True}
        risen, refused = trend.pair({"phases": {"meadow": cold}}, {"phases": {"meadow": whole}})
        self.assertEqual((risen, refused), ([], [("meadow", "drawn incomplete in control")]))
        with tempfile.TemporaryDirectory(dir=".") as folder:
            for stamp, phase in (("20261101T000000Z-a", cold), ("20261102T000000Z-b", whole)):
                Path(folder, f"{stamp}.json").write_text(json.dumps({"phases": {"meadow": phase}}))
            with contextlib.redirect_stdout(io.StringIO()):
                self.assertEqual(trend.report("quest-2", "meadow", folder), [])

    def test_a_comparison_holds_only_phases_pinned_at_one_step(self):
        """A governed stress run read camera phases at 6.3 ms where, pinned at step 6, the same change read 12.55 to
        13.54 ms against 13.14 to 13.73 before: the governor's figure, not the change's."""
        seen = {"p50": 13.0, "draws": 100, "prims": 1000}
        pinned = lambda ms, step=6: {**seen, "gpu_ms": ms, "step": step, "pinned": True}
        governed = {**seen, "gpu_ms": 6.3, "step": 6, "pinned": False}
        cases = {
            "pinned": (pinned(13.14), pinned(12.55), None),
            "governed": (pinned(13.14), governed, "candidate governed at step 6"),
            "unrecorded": ({**seen, "gpu_ms": 13.14, "step": 6}, pinned(12.55), "control unrecorded pin at step 6"),
            "steps differ": (pinned(13.14), pinned(12.55, 7), "control at step 6, candidate at step 7"),
        }
        for case, (control, candidate, why) in cases.items():
            with self.subTest(case=case):
                with contextlib.redirect_stdout(io.StringIO()):
                    _, refused = trend.pair({"phases": {"camera": control}}, {"phases": {"camera": candidate}})
                self.assertEqual(refused, [("camera", f"not pinned at one step: {why}")] if why else [])
                with tempfile.TemporaryDirectory(dir=".") as folder:
                    record = Path(folder) / "record.json"
                    record.write_text(json.dumps({"budget_gpu_ms": 11.111, "phases": {
                        "pair/camera/2x/0": candidate, "pair/camera/none/0": control,
                        "pair/camera/none/1": control, "pair/camera/2x/1": candidate}}))
                    for args in ([], ["--price", "x", "x", "2", "pair/camera/2x/0=pair/camera/none/0"]):
                        result = subprocess.run([sys.executable, str(SCRIPTS / "paired.py"), str(record), *args],
                                                capture_output=True, text=True)
                        self.assertEqual(result.returncode != 0, why is not None, result.stderr)
                        if why:
                            self.assertIn("not pinned at one step", result.stderr)
                            self.assertIn("governed" if case == "governed" else "step", result.stderr)


class StressScene(unittest.TestCase):
    def test_only_a_wipe_phase_measures_taking_a_garden_away(self):
        """A second's row takes the label current when it is written, which can be a long frame after the second
        ends, so a clear or wipe is two seconds clear of the next measured phase."""
        steps = json.loads((SCRIPTS.parent / "demo/stress.json").read_text())
        label, since, measured = "-", None, []
        for i, step in enumerate(steps):
            if step["op"] == "label":
                label = step["name"]
                if since is not None and since < 2 and label != "-":
                    measured.append(f"{label} starts {since:g} s after a clear")
                if label != "-":
                    since = None
            elif step["op"] in ("clear", "bare") and not label.startswith("wipe/"):
                if label != "-":
                    measured.append(f"step {i} {step['op']} in {label}")
                since = 0.0
            elif since is not None:
                since += step.get("seconds", 0)
        self.assertEqual(measured, [])
        self.assertIn({"op": "label", "name": "wipe/village"}, steps)
