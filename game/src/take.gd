class_name Take
extends Node

## The bus stays, muted and empty: removed while the microphone's last buffer fades, that buffer would fall back to
## the master bus and be heard.
const BUS := "Take"
## The longest stall ridden out without losing microphone frames.
const BUFFER_SECONDS := 5.0
var play_log: PlayLog
var speech: Speech
var _capture := AudioEffectCapture.new()
var _microphone := AudioStreamPlayer.new()


func _init(into: PlayLog, live: Speech = null) -> void:
	assert((into == null) != (live == null))
	if live:
		process_priority = -1 # Read before Session poses and sends the face.
	speech = live
	play_log = into
	add_child(_microphone)


func _ready() -> void:
	# Android prompts the wearer when a microphone opens and keeps it open past the take; the arming tool grants it first.
	if OS.has_feature("android") and not "android.permission.RECORD_AUDIO" in OS.get_granted_permissions():
		push_warning("microphone input needs RECORD_AUDIO granted before it starts; nothing is captured")
		queue_free()
		return
	var bus := Soundscape.bus(BUS)
	AudioServer.set_bus_mute(bus, true)
	_capture.buffer_length = 0.1 if speech else BUFFER_SECONDS
	AudioServer.add_bus_effect(bus, _capture)
	_microphone.stream = AudioStreamMicrophone.new()
	_microphone.bus = BUS
	_microphone.play()


func _process(_delta: float) -> void:
	if play_log and play_log.ended():
		queue_free()
		return
	feed(_capture.get_buffer(_capture.get_frames_available()), AudioServer.get_mix_rate())


func _notification(what: int) -> void:
	if speech and (what == NOTIFICATION_PAUSED or what == NOTIFICATION_UNPAUSED):
		speech.reset()
		_capture.clear_buffer()


func feed(frames: PackedVector2Array, rate: float) -> void:
	if speech:
		speech.listen(frames, rate)
	else:
		play_log.listen(frames)


func _exit_tree() -> void:
	_microphone.stop()
	var bus := AudioServer.get_bus_index(BUS)
	if bus == -1:
		return
	var i := Soundscape.effect_index(bus, _capture)
	if i >= 0:
		AudioServer.remove_bus_effect(bus, i)
