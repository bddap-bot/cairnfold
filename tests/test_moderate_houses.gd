extends "res://../tests/support/booted.gd"

var world: World


func _run() -> void:
	await process_frame
	world = main.world
	await _a_fresh_meadow_takes_two_long_stone_houses()
	finish()


func _a_fresh_meadow_takes_two_long_stone_houses() -> void:
	var before := _walls()
	var long := [12.76, WallTool.HOUSE_SIZE.y]
	await play([{"op": "house", "at": [0, 0], "size": long, "seconds": 0.3}])
	main.water_tool.settle()
	await frames(120)
	await play([{"op": "house", "at": [0, 30], "size": long, "seconds": 0.3}])
	main.water_tool.settle()
	await frames(120)
	print("moderate-houses: fill %.3f, charges %s" % [world.fill(), Budget.charges(world.units)])
	var built := _walls().filter(func(w: Wall) -> bool: return not w in before)
	check(built.size() == 2, "a fresh meadow takes two stone houses of 12.76 by 4.5 m: %d built" % built.size())
	for w: Wall in built:
		check(w.layout.finish == WallLayout.Finish.BARE and is_equal_approx(w.layout.height, WallTool.HOUSE_HEIGHT), "each a stone house %.1f m high" % WallTool.HOUSE_HEIGHT)
	check(world.fill() <= 1.0, "and both fit the budget: fill %.3f" % world.fill())


func _walls() -> Array:
	var out := []
	for w: Wall in world.wall_tool.walls:
		out.append(w)
	return out
