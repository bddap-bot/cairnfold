extends "res://../tests/support/suite.gd"

## A sheer surface shows what lies behind it as it is lit: a scene buffer that clips light the eye sees as white turns it
## grey, and one that divides both sides of a multiplying blend by its range darkens it.

const LIT := 3.5


func _run() -> void:
	var view := SubViewport.new()
	view.size = Vector2i(64, 64)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var eye := Camera3D.new()
	eye.environment = Environment.new()
	eye.environment.background_mode = Environment.BG_COLOR
	eye.environment.background_color = Color.BLACK
	view.add_child(eye)
	view.add_child(_sheet(-2.0, "ALBEDO = vec3(%f);" % LIT))
	var veil := _sheet(-1.0, "ALBEDO = vec3(0.0); ALPHA = 0.5;")
	view.add_child(veil)
	var shown := await _shown(view)
	# The buffer holds square roots, which the blend halves.
	check(absf(shown - LIT * 0.25) < 0.02, "half a black veil over %.1f times white leaves %.3f, not %.3f" % [LIT, LIT * 0.25, shown])
	veil.queue_free()
	view.add_child(_sheet(-1.0, "ALBEDO = vec3(0.2);", ", blend_mul"))
	shown = await _shown(view)
	check(absf(shown - LIT * 0.2) < 0.02, "a multiplying sheet of 0.2 leaves %.3f, not %.3f" % [LIT * 0.2, shown])
	view.queue_free()
	await process_frame
	finish()


func _shown(view: SubViewport) -> float:
	return (await drawn(view)).get_pixel(32, 32).srgb_to_linear().r


func _sheet(z: float, light: String, modes := "") -> MeshInstance3D:
	var sheet := MeshInstance3D.new()
	sheet.mesh = QuadMesh.new()
	(sheet.mesh as QuadMesh).size = Vector2(8, 8)
	sheet.position.z = z
	var shader := Shader.new()
	shader.code = "shader_type spatial;\nrender_mode unshaded%s;\nvoid fragment() { %s }" % [modes, light]
	var material := ShaderMaterial.new()
	material.shader = shader
	sheet.material_override = material
	return sheet
