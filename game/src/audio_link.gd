class_name AudioLink
extends Node

## AudioLink's texture of everything the master bus plays, as Avatar Workshop's `AvatarAudioLink` computes it, held in
## the global shader uniform `audio_link` (FORMAT_RF, `AvatarAudioLink.WIDTH` × `HEIGHT`) for avatar materials to read.
## It is kept only while a node in READERS is in the tree; only then does its capture sit on the master bus, last,
## so it hears every effect before it.

const READERS := &"audio_link_readers"
const UNIFORM := &"audio_link"
const RATE := 48000.0
## A hitch longer than this would leave the capture full, and it keeps the oldest frames, not the newest.
const BUFFER_SECONDS := 1.0

var texture := ImageTexture.create_from_image(Image.create(AvatarAudioLink.WIDTH, AvatarAudioLink.HEIGHT, false, Image.FORMAT_RF))
var _capture := AudioEffectCapture.new()
var _analysis := Analysis.new()
var _running: Analysis
var _task := -1
## Captured at the mix rate since the last step started.
var _heard := PackedVector2Array()
var _owed := 0.0


## One analysis from its first step: the core's state, the newest samples at RATE, and where resampling left off.
## Safe on a worker while nothing else touches it.
class Analysis:
	var link := AvatarAudioLink.new()
	var window := PackedVector2Array()
	var image: Image
	## Where the next sample at RATE falls, in samples heard after the last one; -1 is the last one.
	var _at := 0.0
	var _last := Vector2.ZERO

	func step(delta: float, heard: PackedVector2Array, rate: float) -> void:
		window.append_array(resampled(heard, rate))
		if window.size() > AvatarAudioLink.SAMPLES:
			window = window.slice(window.size() - AvatarAudioLink.SAMPLES)
		var texels := link.step(delta, window)
		image = Image.create_from_data(AvatarAudioLink.WIDTH, AvatarAudioLink.HEIGHT, false, Image.FORMAT_RF, texels.to_byte_array())

	## `heard` at `rate`, linearly interpolated to RATE, continuing from the last call.
	func resampled(heard: PackedVector2Array, rate: float) -> PackedVector2Array:
		if rate == RATE:
			return heard
		var stride := rate / RATE
		var n := heard.size()
		var out := PackedVector2Array()
		out.resize(maxi(ceili((n - 1 - _at) / stride), 0))
		var p := _at
		for k in out.size():
			var i := floori(p)
			out[k] = (_last if i < 0 else heard[i]).lerp(heard[mini(i + 1, n - 1)], p - i)
			p += stride
		_at = p - n
		if n > 0:
			_last = heard[n - 1]
		return out


func _ready() -> void:
	_capture.buffer_length = BUFFER_SECONDS
	RenderingServer.global_shader_parameter_set(UNIFORM, texture)


func _process(delta: float) -> void:
	if _task != -1 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		if _running == _analysis:
			texture.update(_running.image)
	var at := Soundscape.effect_index(0, _capture)
	if not get_tree().has_group(READERS):
		if at >= 0:
			AudioServer.remove_bus_effect(0, at)
			_analysis = Analysis.new()
			_heard = PackedVector2Array()
			_owed = 0.0
		return
	if at >= 0:
		_heard.append_array(_capture.get_buffer(_capture.get_frames_available()))
	if at == -1 or at != AudioServer.get_bus_effect_count(0) - 1:
		if at >= 0:
			AudioServer.remove_bus_effect(0, at)
		AudioServer.add_bus_effect(0, _capture)
	var rate := AudioServer.get_mix_rate()
	var keep := ceili(AvatarAudioLink.SAMPLES * rate / RATE) + 1
	if _heard.size() > keep:
		_heard = _heard.slice(_heard.size() - keep)
	_owed += delta
	if _task == -1:
		_running = _analysis
		_task = WorkerThreadPool.add_task(_analysis.step.bind(_owed, _heard, rate), false, "AudioLink")
		_heard = PackedVector2Array()
		_owed = 0.0


func _exit_tree() -> void:
	var at := Soundscape.effect_index(0, _capture)
	if at >= 0:
		AudioServer.remove_bus_effect(0, at)
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
