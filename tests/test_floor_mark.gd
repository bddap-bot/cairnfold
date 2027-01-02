extends "res://../tests/support/booted.gd"


func _run() -> void:
	await process_frame
	var world: World = main.world
	world.limit = INF
	world.restore({"seq": 0, "cmds": []})
	var points := WallLayout.rectangle(world.terrain.ground(-6, -20), world.terrain.ground(0, -20), 5.0)
	var centre := world.terrain.ground(-3, -20)
	world.submit({"op": "wall", "walls": [wall_data({"points": PackedVector3Array(points), "seed": 3, "closed": true, "roof": roof_data({"center": centre, "radius": 2.5, "pitch": 1.4, "seed": 4})})]})
	lay_walls(main.tool)
	world.marks.settle()
	var house: Wall = main.tool.walls[0]
	check(world.marks.laid_bare(centre.x, centre.z) > 0.9, "a house stands on trodden earth")

	check(main.fitting_tool.fit({"what": "opening", "wall": house, "s": 3.0, "y": 1.4, "style": WallLayout.Family.COTTAGE, "size": 1.0}), "a window is sent")
	check(world.state.walls[house.id].openings.size() == 1, "the house takes the window")
	check(world.marks.caught_up(), "a window wears no ground again")

	var moved := PackedVector3Array()
	for p: Vector3 in world.state.walls[house.id].points:
		moved.append(world.terrain.ground(p.x + 12.0, p.z))
	world.submit({"op": "reshape", "of": "walls", "id": house.id, "data": {"points": moved}})
	check(world.state.walls[house.id].points[0].is_equal_approx(moved[0]), "the house moves")
	world.marks.settle()
	check(world.marks.laid_bare(centre.x + 12.0, centre.z) > 0.9, "the earth goes with it")
	check(world.marks.laid_bare(centre.x - 1.0, centre.z) < 0.1, "the meadow comes back where it stood")
	check(world.marks.replayed()[-1][1] == hash(world.marks.laid.get_data()), "the ground matches one worn from nothing")

	world.restore(world.snapshot())
	world.marks.settle()
	check(world.marks.laid_bare(centre.x + 12.0, centre.z) > 0.9, "a garden laid again keeps the earth")
	finish()
