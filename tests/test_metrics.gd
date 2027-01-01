extends "res://../tests/support/suite.gd"


func _initialize() -> void:
	_frame_mean()
	_every_flush_leaves_whole_json_with_every_second()
	_stalls_are_not_capped_by_engine_delta()
	_eye_frusta_swing_is_the_widest_edge_change()
	_frames_tally_by_activity()
	_late_and_refresh_follow_the_runtime_rate()
	await _a_landing_keeps_every_frame_of_its_window()
	await _head_motion_is_moving()
	_a_stall_names_what_ran_in_it()
	_a_recorded_stall_reads_back()
	_each_frame_splits_the_main_thread()
	await _the_engine_splits_its_frames()
	_a_pause_is_no_frame()
	_drm_usage_reads_a_clients_counters()
	_a_second_splits_the_gpu_between_the_game_and_other_processes()
	_this_process_reads_its_own_drm_fds()
	finish()


func _read(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


## A clock moved only by the frames given, so a host preempting the test between frames lengthens none.
static func _frames(m: Metrics) -> Callable:
	var now := [m._last_tick]
	m.clock = func() -> int: return now[0]
	return func(ms: float) -> void:
		now[0] += int(ms * 1000.0)
		m._process(ms / 1000.0)


func _every_flush_leaves_whole_json_with_every_second() -> void:
	var path := OS.get_cache_dir().path_join("cairnfold-test-metrics-%d.json" % OS.get_process_id())
	var m := Metrics.new(path)
	m.info = {"xr": false, "label": "a long label to shrink later"}
	m.flush()
	var d: Variant = _read(path)
	check(d is Dictionary and d.seconds == [] and d.info.label == "a long label to shrink later", "an empty flush is whole JSON")
	m._seconds.append({"t": 1.0})
	m._seconds.append({"t": 2.0})
	m.flush()
	m.info.label = "b"
	m._seconds.append({"t": 3.0})
	m.flush()
	d = _read(path)
	check(d is Dictionary and d.seconds.map(func(s): return s.t) == [1.0, 2.0, 3.0], "every second is kept once, in order: %s" % [d])
	check(d is Dictionary and d.info.label == "b", "info is the latest")
	m.flush()
	check(_read(path) == d, "a flush with nothing new changes nothing")
	m.free()
	DirAccess.remove_absolute(path)


func _stalls_are_not_capped_by_engine_delta() -> void:
	var m := Metrics.new("user://unused-metrics-test.json")
	m.clock = func() -> int: return m._last_tick + 100000
	m._process(0.05)
	check(m._deltas[0] >= 99.0, "a 100 ms stall is recorded even when engine delta is capped to 50 ms")
	m.free()


func _eye_frusta_swing_is_the_widest_edge_change() -> void:
	var a := Metrics.eye_half_angles(Projection.create_frustum(-1.0, 1.0, -1.0, 1.0, 1.0, 100.0))
	check(a.size() == 4 and absf(a[0] - 45.0) < 0.001 and absf(a[3] - 45.0) < 0.001, "a symmetric 90 degree frustum has 45 degree edges: %s" % [a])
	var b := Metrics.eye_half_angles(Projection.create_frustum(-1.0, 1.2, -1.0, 1.0, 1.0, 100.0))
	var lo := a.duplicate()
	var hi := a.duplicate()
	for i in b.size():
		lo[i] = minf(lo[i], b[i])
		hi[i] = maxf(hi[i], b[i])
	check(absf(Metrics.spread(lo, hi) - (rad_to_deg(atan(1.2)) - 45.0)) < 0.001, "the swing is the widest edge's change")
	check(Metrics.spread(a, a) == 0.0, "frusta that hold still swing 0")


## 18 ms is on time at 72 Hz but late against the 16.7 ms line of the 90 Hz the session began at.
func _late_and_refresh_follow_the_runtime_rate() -> void:
	var m := Metrics.new(OS.get_cache_dir().path_join("cairnfold-test-refresh-%d.json" % OS.get_process_id()))
	m.info = {"refresh_hz": 90.0}
	var hz := [90.0]
	m.refresh = func() -> float: return hz[0]
	hz[0] = 72.0
	var frame := _frames(m)
	for i in 50:
		frame.call(18.0)
	m._acc = 1.0
	frame.call(13.9)
	m._finish_row()
	var row: Dictionary = m._seconds[-1]
	check(row.refresh_hz == 72.0 and row.late == 0 and row.frames == 51, "a second at 72 Hz reads 72 Hz with no 18 ms frame late: %s" % [row])
	check(m.is_late(21.0) and not m.is_late(20.0), "late is past 1.5 refresh periods of the rate the runtime runs")
	m.free()


func _frames_tally_by_activity() -> void:
	var by := {}
	Metrics.tally(by, "moving", 13.9, false, 2.0, 9.0)
	Metrics.tally(by, "moving", 30.2, true, 4.0, -1.0)
	Metrics.tally(by, "still", 13.9, false, 1.0, 8.0)
	var m: Dictionary = by.moving
	check(m.frames == 2 and m.late == 1 and is_equal_approx(m.max, 30.2), "a tag counts its frames, late ones and the worst: %s" % [m])
	check(m.hist == {"27": 1, "60": 1}, "frame times fall in half-millisecond bins: %s" % [m.hist])
	check(is_equal_approx(m.cpu_ms, 6.0) and is_equal_approx(m.gpu_ms, 9.0) and m.gpu_frames == 1, "GPU time sums only over frames that have one")
	check(by.still.frames == 1, "tags count apart")
	var row: Variant = JSON.parse_string(JSON.stringify(by))
	check(row.moving.hist["27"] == 1, "the histogram survives JSON")


func _a_landing_keeps_every_frame_of_its_window() -> void:
	var m := Metrics.new(OS.get_cache_dir().path_join("cairnfold-test-landing-%d.json" % OS.get_process_id()))
	m.info = {"refresh_hz": 72.0, "label": "-"}
	var origin := Node3D.new()
	var head := Node3D.new()
	origin.add_child(head)
	root.add_child(origin)
	await process_frame
	m.head = head
	var frame := _frames(m)
	frame.call(13.9)
	m._acc = 0.0
	m.info.label = "standing/along"
	origin.position = Vector3(-10.5, 4.5, 3.5)
	frame.call(15.0)
	for i in 10:
		frame.call(13.9)
	frame.call(21.3)
	for i in 40:
		frame.call(13.9)
	frame.call(30.0)
	var w: Dictionary = m._landings[0]
	check(m._landings.size() == 1 and w.label == "standing/along", "one move opens one window under its phase: %s" % [m._landings])
	check(w.frames_ms[0] >= 15.0 and w.frames_ms[0] < 15.5, "the window starts at the frame the origin is seen moved in: %s" % [w.frames_ms.slice(0, 3)])
	check(w.max >= 21.3 and w.max < 22.0 and w.late == 1, "a late frame after the move frame counts against the landing: %s" % [w])
	var lasted: float = w.frames_ms.reduce(func(a: float, b: float) -> float: return a + b, 0.0)
	check(lasted >= Metrics.LANDING_S * 1000.0 and lasted < Metrics.LANDING_S * 1000.0 + 25.0, "the window lasts LANDING_S: %s ms" % lasted)
	m._landings.clear()
	for i in 10:
		origin.position.x += 0.01
		frame.call(13.9)
	check(m._landings.is_empty() and m._landing.frames_ms.size() == 10, "a glide is one landing, not one a frame: %s" % [m._landing])
	m._landing = {}
	frame.call(13.9)
	origin.rotate_y(0.5)
	frame.call(13.9)
	check(not m._landing.is_empty(), "turning the play space in place is a landing")
	frame.call(13.9)
	origin.position.x += 1.0
	m._acc = 1.0
	frame.call(13.9)
	m._finish_row()
	var row: Dictionary = m._seconds[-1]
	check(m._landings.is_empty() and row.landings.size() == 1 and row.landings[0].frames_ms.size() == 2, "a window closed by the next move goes out with its second: %s" % [row.get("landings")])
	origin.free()
	m.free()


func _head_motion_is_moving() -> void:
	var m := Metrics.new("")
	var head := Node3D.new()
	root.add_child(head)
	await process_frame
	m.head = head
	check(m._tags(1.0 / 72.0) == ["still"], "the first frame has no motion to measure")
	check(m._tags(1.0 / 72.0) == ["still"], "a head holding still is still")
	head.rotate_y(deg_to_rad(1.0))
	check(m._tags(1.0 / 72.0) == ["moving"], "a head turning 72 degrees a second is moving")
	head.position.x += 0.001
	check(m._tags(1.0 / 72.0) == ["still"], "a head drifting 7 cm a second is still")
	m.activity = func() -> Array: return ["building", "coop"]
	check(m._tags(1.0 / 72.0) == ["building", "coop"], "building is not still, and co-op counts beside it")
	m.activity = func() -> Array: return ["coop"]
	check(m._tags(1.0 / 72.0) == ["coop", "still"], "co-op alone is still too")
	head.free()
	m.free()


func _a_stall_names_what_ran_in_it() -> void:
	var m := Metrics.new(OS.get_cache_dir().path_join("cairnfold-test-stall-%d.json" % OS.get_process_id()))
	m.info = {"refresh_hz": 72.0, "label": "-"}
	var frame := _frames(m)
	frame.call(13.9)
	Metrics.note("world: applying wipe", 420.0)
	Metrics.note("world: applying paint", 1.0)
	m._acc = 1.0
	frame.call(430.0)
	check(m._seconds.is_empty(), "the stall's second waits for the frame after it, which reports its split")
	frame.call(13.9)
	m._finish_row()
	var row: Dictionary = m._seconds[-1]
	var stalls: Array = row.get("stalls", [])
	check(stalls.size() == 1 and stalls[0].ms >= 430.0 and stalls[0].ms < 435.0, "the stall is listed with its length: %s" % [stalls])
	check(not stalls.is_empty() and stalls[0].notes == [{"what": "world: applying wipe", "ms": 420.0}], "with the long work noted in it and not the short: %s" % [stalls])
	check(not stalls.is_empty() and stalls[0].has("main_ms") and stalls[0].has("main_after_ms") and stalls[0].tags == ["still"], "the split of the engine frames it spans, and what the player was doing")
	frame.call(13.9)
	m._acc = 1.0
	frame.call(13.9)
	m._finish_row()
	check(not m._seconds[-1].has("stalls"), "a second without one lists none")
	for ms: float in [60.0, 70.0, 80.0, 90.0, 300.0, 55.0]:
		frame.call(ms)
	m._acc = 1.0
	frame.call(13.9)
	m._finish_row()
	var kept: Array = m._seconds[-1].stalls.map(func(stall: Dictionary) -> int: return roundi(stall.ms / 10.0) * 10)
	check(kept == [70, 80, 90, 300], "a second of many lists its longest, in order: %s" % [kept])
	m.free()


func _a_recorded_stall_reads_back() -> void:
	var folder := OS.get_cache_dir().path_join("cairnfold-test-recorded-stall-%d" % OS.get_process_id())
	var log := PlayLog.new(folder)
	var m := Metrics.new(folder.path_join("metrics.json"))
	m.play_log = log
	m.info = {"refresh_hz": 72.0, "label": "-"}
	var frame := _frames(m)
	frame.call(13.9)
	Metrics.note("world: applying wipe", 420.0)
	m._acc = 1.0
	frame.call(430.0)
	frame.call(13.9)
	m.close()
	var scripts := ProjectSettings.globalize_path("res://../scripts")
	var at := ProjectSettings.globalize_path(folder)
	var out := []
	var code := OS.execute("python3", [scripts.path_join("sessions.py"), at], out, true)
	check(code == 0 and out[0].contains(" ms  still  ") and out[0].contains(", pipelines ") and out[0].contains(": world: applying wipe 420 ms"),
		"scripts/sessions.py lists the stall the session recorded: %s" % [out])
	out = []
	code = OS.execute("bash", ["-c", "cd '%s' && stat -c '%%s %%n' * | python3 '%s' ." % [at, scripts.path_join("deletable.py")]], out, true)
	check(code == 0 and out[0].split("\n", false) == PackedStringArray(["%s-0000.jsonl" % log.session_id]),
		"scripts/deletable.py takes the ended session's chunk and nothing else: %s" % [out])
	m.free()
	for name in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(name))
	DirAccess.remove_absolute(folder)


func _a_pause_is_no_frame() -> void:
	var m := Metrics.new(OS.get_cache_dir().path_join("cairnfold-test-pause-%d.json" % OS.get_process_id()))
	m.info = {"refresh_hz": 72.0, "label": "-"}
	var frame := _frames(m)
	frame.call(13.9)
	m._notification(Node.NOTIFICATION_UNPAUSED)
	frame.call(60000.0)
	m._acc = 1.0
	frame.call(13.9)
	m._finish_row()
	var row: Dictionary = m._seconds[-1]
	check(absf(row.get("paused_s", 0.0) - 60.0) < 0.1, "the paused span is counted as paused: %s" % [row])
	check(row.max < 20.0 and row.frames == 2 and not row.has("stalls"), "and is no frame, nor a stall: %s" % [row])
	m.free()


func _frame_mean() -> void:
	var metrics := Metrics.new("")
	var summary := metrics.summary(PackedFloat32Array([10.0, 10.0, 10.0, 30.0]))
	check(summary.mean == 15.0 and summary.p50 == 10.0, "frame mean includes the long frame rather than reporting the median")
	metrics.free()


func _each_frame_splits_the_main_thread() -> void:
	var m := Metrics.new(OS.get_cache_dir().path_join("cairnfold-test-split-%d.json" % OS.get_process_id()))
	m.info = {"refresh_hz": 72.0, "label": "-"}
	var times := [{"xr_wait": 0.008, "physics": 0.001, "scripts": 0.002, "sync": 0.0, "draw": 0.002, "other": 0.0009}]
	m.frame_times = func() -> Dictionary: return times[0]
	var frame := _frames(m)
	frame.call(13.9)
	for i in 9:
		frame.call(13.9)
	times[0] = {"xr_wait": 0.0, "physics": 0.001, "scripts": 0.02, "sync": 0.0005, "draw": 0.004, "other": 0.0023}
	m._acc = 1.0
	frame.call(27.8)
	m._finish_row()
	var row: Dictionary = m._seconds[-1]
	var main: Dictionary = row.get("main_ms", {})
	check(main.keys() == Metrics.MAIN_PHASES, "every phase has its distribution: %s" % [main])
	check(is_equal_approx(main.xr_wait.p50, 8.0) and is_equal_approx(main.xr_wait.max, 8.0) and is_equal_approx(main.scripts.max, 20.0) and is_equal_approx(main.scripts.p50, 2.0), "each phase's frames summarise apart: %s" % [main])
	check(is_equal_approx(main.other.p50, 0.9) and is_equal_approx(main.other.max, 2.3), "and the rest of the frame: %s" % [main.other])
	check(is_equal_approx(row.cpu_ms.max, 25.5) and is_equal_approx(row.cpu_ms.p50, 5.0), "the main thread's work leaves the runtime's wait out: %s" % [row.cpu_ms])
	check(row.on_cpu_ms.max > 0.0 and row.on_cpu_ms.max < 1000.0, "and its time on a CPU is the kernel's own count: %s" % [row.on_cpu_ms])
	m._sched[0] -= 5_000_000_000
	m._acc = 1.0
	frame.call(13.9)
	m._finish_row()
	row = m._seconds[-1]
	check(row.on_cpu_ms.max >= 5000.0 and row.on_cpu_ms.max < 6000.0, "in milliseconds: %s" % [row.on_cpu_ms])
	m._acc = 1.0
	frame.call(13.9)
	m._finish_row()
	row = m._seconds[-1]
	check(row.on_cpu_ms.max < 1000.0, "and each second's its own: %s" % [row.on_cpu_ms])
	m.free()


func _the_engine_splits_its_frames() -> void:
	await frames(3)
	var times := Performance.get_frame_times()
	check(times.keys() == Metrics.MAIN_PHASES, "the engine reports every phase: %s" % [times])
	var spent: float = times.values().reduce(func(a: float, b: float) -> float: return a + b, 0.0)
	check(spent > 0.0 and times.values().all(func(t: float) -> bool: return t >= 0.0), "a frame's phases fill its length: %s" % [times])


func _drm_usage_reads_a_clients_counters() -> void:
	var info := "pos:\t0\ndrm-driver:\tmsm\ndrm-client-id:\t30\ndrm-engine-gpu:\t904 ns\ndrm-engine-capacity-gpu:\t4\ndrm-cycles-gpu:\t596\n"
	check(Metrics.drm_usage(info) == ["30", 904, 596], "a client's busy ns and cycles: %s" % [Metrics.drm_usage(info)])
	check(Metrics.drm_usage("drm-client-id:\t7\ndrm-engine-render:\t5 ns\n") == ["7", 5, -1], "a driver without cycles reads -1")
	check(Metrics.drm_usage("pos:\t0\n").is_empty(), "a fd that names no client is none")
	check(Metrics.drm_usage("drm-client-id:\t25\ndrm-engine-gpu:\t10 ns\ndrm-cycles-gpu:\t18446744073709419613\n") == ["25", 10, -1],
		"a cycle counter wrapped below zero is no reading")


func _a_second_splits_the_gpu_between_the_game_and_other_processes() -> void:
	var was := {"1": [1000000, 900000, ""], "2": [5000000, -1, "vrcompositor"], "3": [0, 0, "vrcompositor"]}
	var now := {"1": [5000000, 1300000, ""], "2": [7000000, -1, "vrcompositor"], "3": [500000, 0, "vrcompositor"],
		"4": [9000000, 0, "eyetracking"]}
	var row := Metrics.gpu_second(was, now)
	check(is_equal_approx(row.gpu_ms, 4.0), "the game's busy time: %s" % [row])
	check(row.gpu_cycles_per_busy_us == 100.0, "400000 cycles over 4 ms of busy time is 100 a microsecond: %s" % [row])
	check(row.others_gpu_ms.keys() == ["vrcompositor"] and is_equal_approx(row.others_gpu_ms.vrcompositor, 2.5),
		"another process's clients sum by its name, and a client first seen this second counts nothing: %s" % [row])
	check(Metrics.gpu_second({}, now).is_empty(), "a first reading has no second")
	var gone := Metrics.gpu_second(was, {"2": [7000000, -1, "vrcompositor"]})
	check(not gone.has("gpu_ms") and not gone.has("gpu_cycles_per_busy_us"), "a second without the game's clients has no game time: %s" % [gone])
	var back := Metrics.gpu_second(was, {"1": [500000, 950000, ""], "2": [4000000, -1, "vrcompositor"]})
	check(back.is_empty(), "a counter that ran backwards counts nothing: %s" % [back])
	check(Metrics.drm_usage("drm-client-id:\t9\ndrm-engine-gpu:\t18446744073709419613 ns\n").is_empty(), "a wrapped busy count is no reading")


func _this_process_reads_its_own_drm_fds() -> void:
	var me := str(OS.get_process_id())
	for at in Metrics.drm_fds():
		check(at[0].begins_with("/proc/") and at[0].contains("/fdinfo/"), "a DRM fd names its info: %s" % [at])
		check(at[0].begins_with("/proc/%s/" % me) == at[1].is_empty(), "only this process's fds go unnamed: %s" % [at])
