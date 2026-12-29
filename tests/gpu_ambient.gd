extends "res://../tests/support/suite.gd"

## Avatars' toon materials take the mean of the sky as their ambient light and the sun's own, at noon as by night.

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
	shader.code = """shader_type spatial;
render_mode unshaded;
global uniform vec3 %s;
global uniform vec3 %s;
global uniform vec3 sun_light;
global uniform vec3 sky_horizon;
global uniform vec3 sky_zenith;
global uniform float sky_ambient;
void fragment() {
	vec3 taken = SCREEN_UV.y < 0.5 ? %s : %s;
	vec3 given = SCREEN_UV.y < 0.5 ? mix(sky_horizon, sky_zenith, 0.5) * sky_ambient : sun_light;
	ALBEDO = SCREEN_UV.x < 0.5 ? taken : given;
}
""" % [Look.RenderState.AMBIENT_UNIFORM, Look.RenderState.SUN_UNIFORM, Look.RenderState.AMBIENT_UNIFORM, Look.RenderState.SUN_UNIFORM]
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
		for row in ["sky's mean", "sun's light"]:
			var y := SIZE / 4 if row == "sky's mean" else SIZE * 3 / 4
			var taken := image.get_pixel(SIZE / 4, y)
			var given := image.get_pixel(SIZE * 3 / 4, y)
			if y < SIZE / 2:
				seen.append(taken.g)
			check(taken.g > 0.0 and taken.is_equal_approx(given), "at %.2f avatars take the %s: %s of %s" % [time, row, taken, given])
	check(seen[0] > seen[1] * 2.0, "noon lights avatars more than night: %.3f, %.3f" % [seen[0], seen[1]])
	view.free()
	stage.free()
	finish()
