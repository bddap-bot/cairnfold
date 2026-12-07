extends "res://../tests/support/suite.gd"

const AvatarTest := preload("res://../tests/test_avatar.gd")
## AudioLink's bands, rows 0 to 3 of column 0: bass, low mids, high mids, treble.
const LOW_MIDS := 1


func _run() -> void:
	_resampling_continues_across_calls()
	await _the_master_bus_lights_audio_links_texture()
	await _a_running_step_is_never_waited_for()
	_avatars_reading_audio_link_join_its_readers()
	_costs()
	await _main_keeps_one_unheard()
	finish()


func _resampling_continues_across_calls() -> void:
	for rate: float in [44100.0, 32000.0, 96000.0]:
		var whole := _sine(300.0, rate, int(rate / 10.0))
		var a := AudioLink.Analysis.new()
		var out := PackedVector2Array()
		var at := 0
		for piece in [1, 0, 733, 2, 1470, 1000000]:
			out.append_array(a.resampled(whole.slice(at, at + piece), rate))
			at = mini(at + piece, whole.size())
		var expected := _sine(300.0, AudioLink.RATE, int((whole.size() - 1) * AudioLink.RATE / rate) + 1)
		var worst := 0.0
		for k in mini(out.size(), expected.size()):
			worst = maxf(worst, absf(out[k].x - expected[k].x))
		check(absi(out.size() - expected.size()) <= 1 and worst < 0.0005,
			"%d Hz resamples to AudioLink's 48 kHz continuously across calls: %d samples for %d, %.5f off at worst" % [rate, out.size(), expected.size(), worst])
	var same := _sine(300.0, AudioLink.RATE, 100)
	check(AudioLink.Analysis.new().resampled(same, AudioLink.RATE) == same, "48 kHz passes as heard")


func _the_master_bus_lights_audio_links_texture() -> void:
	check(ProjectSettings.get_setting("shader_globals/%s" % AudioLink.UNIFORM, {}).get("type") == "sampler2D", "the project declares the uniform a sampler")
	var effects := AudioServer.get_bus_effect_count(0)
	var link := AudioLink.new()
	root.add_child(link)
	var tone := AudioStreamPlayer.new()
	tone.stream = _tone(300.0)
	root.add_child(tone)
	tone.play()
	await frames(30)
	check(AudioServer.get_bus_effect_count(0) == effects and link._task == -1 and link._running == null,
		"without a reader nothing is on the master bus and nothing steps")

	var reader := Node.new()
	reader.add_to_group(AudioLink.READERS)
	root.add_child(reader)
	await process_frame
	check(_last_effect() == link._capture, "a reader puts the capture last on the master bus")
	var lit := await until(func() -> bool: return _bands(link)[LOW_MIDS] > 0.9, "a 300 Hz tone on the master bus fills the low mids")
	if lit:
		await _seconds(1.0)
		await until(func() -> bool: return _bands(link)[0] >= 0.0, "a step ends")
		var bands := _bands(link)
		check(bands[0] == 0.0 and bands[2] == 0.0 and bands[3] == 0.0, "and only them: %s at %d Hz mixing" % [bands, AudioServer.get_mix_rate()])

	var louder := AudioEffectAmplify.new()
	AudioServer.add_bus_effect(0, louder)
	await process_frame
	check(_last_effect() == link._capture and Soundscape.effect_index(0, louder) == AudioServer.get_bus_effect_count(0) - 2,
		"an effect added after it leaves the capture last, after that effect")
	AudioServer.remove_bus_effect(0, Soundscape.effect_index(0, louder))

	tone.stop()
	await until(func() -> bool: return _bands(link)[LOW_MIDS] == 0.0, "silence empties the low mids")
	var heard := link._analysis
	reader.free()
	await process_frame
	check(AudioServer.get_bus_effect_count(0) == effects and Soundscape.effect_index(0, link._capture) == -1,
		"the last reader gone takes the capture off the bus")
	check(link._analysis != heard and link._heard.is_empty() and link._owed == 0.0, "and the next reader starts a new analysis")
	await until(func() -> bool: return link._task == -1, "the last step ends")
	await _seconds(0.2)
	check(link._task == -1, "and nothing steps after")
	tone.free()
	link.free()


## A step still running is skipped, its frames' seconds owed to the next.
func _a_running_step_is_never_waited_for() -> void:
	var link := AudioLink.new()
	root.add_child(link)
	var reader := Node.new()
	reader.add_to_group(AudioLink.READERS)
	root.add_child(reader)
	await process_frame
	await until(func() -> bool: return link._task == -1 or WorkerThreadPool.is_task_completed(link._task), "a first step ends")
	await process_frame
	var held := Semaphore.new()
	var stuck := AudioLink.Analysis.new()
	var task := WorkerThreadPool.add_task(func() -> void: held.wait())
	if link._task != -1:
		WorkerThreadPool.wait_for_task_completion(link._task)
	link._task = task
	link._running = stuck
	link._owed = 0.0
	await frames(4)
	check(is_equal_approx(link._owed, 4.0 / 60.0) and link._task == task,
		"frames go on while a step runs, owing it their seconds: %.4f s" % link._owed)
	held.post()
	await until(func() -> bool: return link._task != task, "the step after a held one starts")
	check(is_zero_approx(link._owed), "and takes the seconds owed")
	reader.free()
	link.free()


func _avatars_reading_audio_link_join_its_readers() -> void:
	var fixture := FileAccess.get_file_as_bytes(Avatar.FIXTURE)
	var plain := Avatar.read(fixture)
	check(plain != null and not plain.reads_audio_link, "an avatar whose materials read no AudioLink is no reader")
	var json := AvatarTest._json(fixture)
	var record: Dictionary = json.extensions.AW_avatar.materials[0]
	record.shader = "poiyomi"
	record.declared["_EnableAudioLink"] = {"float": 1.0}
	var worn := Avatar.read(AvatarTest._glb(json, AvatarTest._bin(fixture)))
	check(worn != null and worn.reads_audio_link, "one whose material reads AudioLink does")
	if worn != null:
		var a := Avatar.open(worn, Color.WHITE)
		check(a.is_in_group(AudioLink.READERS), "and joins the readers")
		a.free()
	if plain != null:
		var a := Avatar.open(plain, Color.WHITE)
		check(not a.is_in_group(AudioLink.READERS), "the other does not")
		a.free()


## Prints what a step costs a worker, at the mix rate and a 90 Hz frame's samples.
func _costs() -> void:
	var rate := AudioServer.get_mix_rate()
	var heard := _sine(300.0, rate, int(rate / 90.0))
	var a := AudioLink.Analysis.new()
	for i in 20:
		a.step(1.0 / 90.0, heard, rate)
	var took := []
	for i in 200:
		var start := Time.get_ticks_usec()
		a.step(1.0 / 90.0, heard, rate)
		took.append(Time.get_ticks_usec() - start)
	print("audio link: a step costs a worker %s µs at %d Hz" % [_spread(took), rate])


## Main adds one AudioLink, which puts nothing on the bus while nobody reads it, and its frames' main-thread cost.
func _main_keeps_one_unheard() -> void:
	boot_main()
	await frames(10)
	var links := main.get_children().filter(func(n: Node) -> bool: return n is AudioLink)
	check(links.size() == 1, "main keeps one AudioLink")
	if links.size() == 1:
		var link: AudioLink = links[0]
		check(Soundscape.effect_index(0, link._capture) == -1, "which puts nothing on the master bus while nobody reads it")
		link.set_process(false)
		var idle := []
		for i in 120:
			var start := Time.get_ticks_usec()
			link._process(1.0 / 60.0)
			idle.append(Time.get_ticks_usec() - start)
			await process_frame
		var reader := Node.new()
		reader.add_to_group(AudioLink.READERS)
		main.add_child(reader)
		link._process(1.0 / 60.0)
		check(_last_effect() == link._capture, "and its capture last behind the game's own effects once one does")
		var read := []
		for i in 120:
			await process_frame
			var start := Time.get_ticks_usec()
			link._process(1.0 / 60.0)
			read.append(Time.get_ticks_usec() - start)
		print("audio link: a frame costs the main thread %s µs unread, %s µs read" % [_spread(idle), _spread(read)])
		reader.free()
		link.set_process(true)
	main.queue_free()
	await process_frame
	main = null


## Median, 90th percentile and most.
static func _spread(samples: Array) -> String:
	samples.sort()
	return "%d / %d / %d" % [samples[samples.size() / 2], samples[samples.size() * 9 / 10], samples.back()]


## Of the host's time, which the mix keeps, where frames under --fixed-fps run as fast as they can.
func _seconds(s: float) -> void:
	var end := Time.get_ticks_msec() + int(s * 1000.0)
	await until(func() -> bool: return Time.get_ticks_msec() >= end, "time passes")


## The bands of the last step, -1 each while a step runs.
func _bands(link: AudioLink) -> Array:
	var done := link._task == -1 or WorkerThreadPool.is_task_completed(link._task)
	return range(4).map(func(row: int) -> float: return link._running.image.get_pixel(0, row).r if done and link._running != null and link._running.image != null else -1.0)


static func _last_effect() -> AudioEffect:
	var n := AudioServer.get_bus_effect_count(0)
	return AudioServer.get_bus_effect(0, n - 1) if n > 0 else null


static func _sine(hz: float, rate: float, count: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.resize(count)
	for i in count:
		var s := 0.25 * sin(TAU * hz * i / rate)
		out[i] = Vector2(s, s)
	return out


## A second of `hz` at amplitude 0.25, looping.
static func _tone(hz: float) -> AudioStreamWAV:
	var rate := 48000
	var pcm := PackedByteArray()
	pcm.resize(rate * 2)
	for i in rate:
		pcm.encode_s16(i * 2, int(0.25 * 32767.0 * sin(TAU * hz * i / rate)))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = rate
	return wav

