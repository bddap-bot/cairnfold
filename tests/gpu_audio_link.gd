extends "res://../tests/support/suite.gd"

## A shader reading the global uniform sees AudioLink's texture: a 300 Hz tone lights the low mids, texel (0, 1).

const SIZE := 16


func _run() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(SIZE, SIZE)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var eye := Camera3D.new()
	view.add_child(eye)
	var shader := Shader.new()
	shader.code = "shader_type spatial;\nrender_mode unshaded;\nglobal uniform sampler2D audio_link;\nvoid fragment() { ALBEDO = vec3(texelFetch(audio_link, ivec2(0, 1), 0).r); }\n"
	var material := ShaderMaterial.new()
	material.shader = shader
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
	check(unread < 0.1, "nothing lights the texture while nobody reads it: %.2f" % unread)
	var reader := Node.new()
	reader.add_to_group(AudioLink.READERS)
	root.add_child(reader)
	var seen := 0.0
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < HANG * 1000 and seen <= 0.5:
		seen = await _seen(view)
	check(seen > 0.5, "a shader reading the global uniform %s sees the tone's band: %.2f" % [AudioLink.UNIFORM, seen])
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
