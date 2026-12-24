extends "res://../tests/support/suite.gd"

## Avatars' toon materials take the mean of the sky as their ambient light, at noon as by night.

const SIZE := 16


func _run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var look := Look.build(stage, Terrain.new())
	var view := SubViewport.new()
	view.size = Vector2i(SIZE, SIZE)
	view.own_world_3d = true
	view.use_hdr_2d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var eye := Camera3D.new()
	view.add_child(eye)
	var shader := Shader.new()
	shader.code = "shader_type spatial;\nrender_mode unshaded;\nglobal uniform vec3 %s;\nglobal uniform vec3 sky_horizon;\nglobal uniform vec3 sky_zenith;\nglobal uniform float sky_ambient;\nvoid fragment() { ALBEDO = SCREEN_UV.x < 0.5 ? %s : mix(sky_horizon, sky_zenith, 0.5) * sky_ambient; }\n" % [Look.RenderState.AMBIENT_UNIFORM, Look.RenderState.AMBIENT_UNIFORM]
	var material := ShaderMaterial.new()
	material.shader = shader
	var quad := MeshInstance3D.new()
	quad.mesh = QuadMesh.new()
	quad.material_override = material
	quad.position = Vector3(0, 0, -0.5)
	view.add_child(quad)
	var seen: Array[float] = []
	for time: float in [0.5, 0.02]:
		look.set_time(time)
		var image := await drawn(view)
		var taken := image.get_pixel(SIZE / 4, SIZE / 2)
		var sky := image.get_pixel(SIZE * 3 / 4, SIZE / 2)
		seen.append(taken.g)
		check(taken.g > 0.0 and taken.is_equal_approx(sky), "at %.2f avatars take the sky's mean: %s of %s" % [time, taken, sky])
	check(seen[0] > seen[1] * 2.0, "noon lights avatars more than night: %.3f, %.3f" % [seen[0], seen[1]])
	view.free()
	stage.free()
	finish()
