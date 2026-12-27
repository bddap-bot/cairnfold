extends "res://../tests/support/suite.gd"


func _run() -> void:
	boot_main()
	await process_frame
	var path := "user://object.json"
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("{}")
	file.close()
	var reader := Driver.new(main, [])
	reader.steps = Driver.read(path, reader._fail)
	check(reader.failed, "non-array script")
	reader.free()
	var before := main.session.avatar
	await _reject({"op": "wear", "file": path, "avatar": 1 - before}, "refused avatar")
	check(main.session.avatar == before, "a refused file never substitutes a built-in")
	await _reject({"op": "wear", "file": "user://missing.vrm"}, "unreadable avatar")
	var crowd := Driver.new(main, [])
	await crowd._wear({"file": path, "unread": "built-in"})
	check(not crowd.failed and main.session.avatar == before, "a bench player whose file this device cannot read stays in the built-in body")
	crowd.free()
	await _reject({"op": "wade", "points": [[0, 0], [1, 1]]}, "missing pond")
	for op in ["bird_smear", "bird_shown", "view_held"]:
		await _reject({"op": op, "shown": true}, op)
	var driver := Driver.new(main, [])
	var bird := Birds.Bird.new()
	bird.carried = true
	main.wildlife.birds.birds.append(bird)
	await driver._befriend({})
	main.wildlife.birds.birds.erase(bird)
	check(driver.failed, "no free bird")
	driver.failed = false
	driver._flock_near(Vector3.UP * 1000, 1.0)
	check(driver.failed, "no perch in reach")
	driver.free()
	finish()


func _reject(step: Dictionary, why: String) -> void:
	var driver := Driver.new(main, [step, {"op": "budget", "bounded": false}])
	main.world.limit = 1.0
	main.add_child(driver)
	await until(func() -> bool: return driver.failed, why)
	await frames(32)
	check(main.world.limit == 1.0, why + " stops the script")
	driver.queue_free()
