extends "res://../tests/support/suite.gd"


static func _ground_share(image: Image) -> float:
	var n := 0
	for y in image.get_height():
		for x in image.get_width():
			if image.get_pixel(x, y).get_luminance() > 0.05:
				n += 1
	return float(n) / (image.get_width() * image.get_height())


func _run() -> void:
	root.mesh_lod_threshold = 0.0
	main = (load("res://main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	main.rig.stature.add(Rig.EYE, 3600.0)
	main.world.submit({"op": "sky", "time": 0.35, "pace": 0.0})
	await until(func() -> bool: return main.look._sky_time == 0.35, "the sky is painted for the hour")
	main.look.bounce.finish()
	main.look.set_process(false)
	await play([{"op": "layer", "name": "all", "mode": "off"}, {"op": "layer", "name": "terrain"}, {"op": "layer", "name": "sun"}])
	var terrain: Terrain = main.world.terrain
	await play([{"op": "view", "eye": [30, terrain.height_at(30, 0) + 6.0, 0], "at": [60, terrain.height_at(60, 0), 0]}])
	var baked := await drawn()
	check(_ground_share(baked) > 0.35, "the rim's slopes fill the lower half of the view: %.2f of it" % _ground_share(baked))
	terrain.set_hump(0, -70, -70, 1.0, 0.01)
	var live := await drawn()
	terrain.clear_hump(0)
	var apart := pixels_apart(baked, live, 2.5 / 255.0)
	check(apart == 0, "a live hump far off leaves the ground shaded as its baked normals shade it: %d pixels apart" % apart)
	finish()
