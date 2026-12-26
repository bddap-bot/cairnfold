extends "res://../tests/support/suite.gd"

## A Poiyomi material whose emission AudioLink adds to at the low mids glows with a 300 Hz tone the game plays.

const Toon = preload("res://addons/avatar_workshop/toon.gd")
const RenderState = preload("res://addons/avatar_workshop/render_state.gd")

const SIZE := 16


func _run() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(SIZE, SIZE)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var eye := Camera3D.new()
	view.add_child(eye)
	var terms := {"anim_toggle": 1.0, "anim_toggle_property": "_AudioLinkAnimToggle", "smoothing": [0.0, 0.0, 0.0, 0.0], "texels": [0, 128, 256, 384, 22 * 128 + 8], "emissions": [{"add": {"band": "lowMid", "range": [0.0, 1.0]}, "multiply": null, "center_out": null}, null, null, null], "matcaps": [null, null, null, null]}
	var record := {"shader": "poiyomi", "keywords": ["_EMISSION"], "declared": {"_Color": {"color": [0, 0, 0, 1]}, "_EmissionColor": {"color": [1, 1, 1, 1]}, "_EmissionStrength": {"float": 0.0}}, RenderState.AUDIO_LINK_TERMS: terms}
	var material := Toon.material(record, [], null, 0, false, [])
	var quad := MeshInstance3D.new()
	quad.mesh = QuadMesh.new()
	quad.material_override = material
	quad.position = Vector3(0, 0, -0.5)
	view.add_child(quad)
	var link := AudioLink.new()
	root.add_child(link)
	var tone := AudioStreamPlayer.new()
	tone.stream = _tone()
	root.add_child(tone)
	tone.play()
	var unread := await _seen(view)
	check(unread < 0.1, "nothing glows while no avatar reads AudioLink: %.2f" % unread)
	var reader := Node.new()
	reader.add_to_group(AudioLink.READERS)
	root.add_child(reader)
	var seen := 0.0
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < HANG * 1000 and seen <= 0.5:
		seen = await _seen(view)
	check(seen > 0.5, "the material's emission follows the tone's band in %s: %.2f" % [AudioLink.UNIFORM, seen])
	reader.free()
	tone.free()
	link.free()
	view.free()
	finish()


func _seen(view: SubViewport) -> float:
	return (await drawn(view)).get_pixel(SIZE / 2, SIZE / 2).r


static func _tone() -> AudioStreamWAV:
	var rate := 48000
	var pcm := PackedByteArray()
	pcm.resize(rate * 2)
	for i in rate:
		pcm.encode_s16(i * 2, int(0.25 * 32767.0 * sin(TAU * 300.0 * i / rate)))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = pcm
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = rate
	return wav
