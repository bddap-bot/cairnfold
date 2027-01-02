extends "res://../tests/support/suite.gd"

const SIZE := Vector2i(1280, 720)
## An evening sun, which grazes the far slopes and lays the ridges' shadows across them.
const EVENING := 0.73
## Centred filters agree at the middle of a shadow's edge, so there a softer one differs by less than half.
const EDGE := 0.5


func _run() -> void:
	root.mesh_lod_threshold = 0.0
	root.size = SIZE
	boot_main()
	await play([
		{"op": "layer", "name": "all", "mode": "off"}, {"op": "layer", "name": "terrain"},
		{"op": "layer", "name": "sun"}, {"op": "layer", "name": "shadows"},
	])
	# The trees' layer hides them and leaves the shade they cast, which is no ridge's.
	for mmi in main.world.flora.get_children():
		if mmi is MultiMeshInstance3D and mmi.multimesh == main.world.flora.crown_shade:
			mmi.visible = false
	await light_settled(EVENING)
	var terrain: Terrain = main.world.terrain
	main.view(terrain.ground(20, -10) + Vector3.UP * 25.0, terrain.ground(55, -10))
	var soft := await _light(0)
	check(main.look.sun.shadow_blur == Look.SHADOW_BLUR_SOFT, "the top step draws the soft filter")
	var plain := await _light(1)
	check(main.look.sun.shadow_blur == Look.SHADOW_BLUR, "the step below draws the plain one")
	await play([{"op": "layer", "name": "shadows", "mode": "off"}])
	# Quality lays shadows on the ground once the sun's own are off; this lifts them.
	await frames(2)
	RenderingServer.global_shader_parameter_set(&"shade_tint", Vector3.ONE)
	var bare := await _light(1)
	var ground := 0
	var shaded := 0
	var softer := 0
	var dark := 0
	var pale := 0
	for i in bare.size():
		if bare[i] < 0.005:
			continue
		ground += 1
		shaded += int(plain[i] < 0.5 * bare[i])
		softer += int(absf(soft[i] - plain[i]) > 0.1 * bare[i])
		dark += int(soft[i] < plain[i] - EDGE * bare[i])
		pale += int(soft[i] > plain[i] + EDGE * bare[i])
	print("ground %d shaded %d softer %d dark %d pale %d" % [ground, shaded, softer, dark, pale])
	check(ground > 400000 and shaded > ground / 5 and shaded < ground * 4 / 5, "the view holds sunlit slopes and ridges' shadows: %d of %d pixels shaded" % [shaded, ground])
	check(softer > ground / 200, "the two filters draw shadows' edges apart: %d of %d pixels" % [softer, ground])
	check(dark < ground / 2000, "the soft filter lays no dark bands on slopes the sun grazes: %d of %d pixels" % [dark, ground])
	check(pale < ground / 2000, "the soft filter lets no sun into a ridge's shadow: %d of %d pixels" % [pale, ground])
	finish()


func _light(step: int) -> PackedFloat32Array:
	await play([{"op": "quality", "step": step}])
	# The ground's meshes take their levels for a new eye, and the sun the step's filter.
	await frames(6)
	var image := await drawn()
	var out := PackedFloat32Array()
	for y in SIZE.y:
		for x in SIZE.x:
			out.append(image.get_pixel(x, y).srgb_to_linear().get_luminance())
	return out
