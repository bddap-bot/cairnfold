extends "res://../tests/support/suite.gd"


func _run() -> void:
	boot_main()
	await process_frame
	await play([
		{"op": "place", "x": 0, "z": 10},
		{"op": "view", "eye": [0, 3.2, 10], "at": [0, 0.4, 0]},
		{"op": "fence", "points": [[-7, 0], [-2.5, 0.5], [2.5, 0.3], [7, -0.3]], "seconds": 2},
	])
	var herds := main.wildlife.herds
	var grazing := func() -> bool: return herds.all().any(func(a: Node3D) -> bool: return a.state == Grazers.State.GRAZE)
	for i in 60 * 180:
		if grazing.call():
			break
		await process_frame
	check(grazing.call(), "a flock grazes by the fence")
	var driver := Driver.new(main, [])
	main.add_child(driver)
	await process_frame
	herds.lie_chance = 1.0
	for a in herds.all():
		if a.state in [Grazers.State.GRAZE, Grazers.State.STAND]:
			herds._graze(a)
			a.timer = 0.3
	await driver._pet({})
	check(not driver.failed, "the driver reaches for no sheep about to lie down")
	finish()
