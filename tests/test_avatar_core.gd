extends "res://../tests/support/suite.gd"

const AvatarScene = preload("res://addons/avatar_workshop/avatar_scene.gd")


func _run() -> void:
	var out := {}
	var task := WorkerThreadPool.add_task(func() -> void:
		var model: Variant = AvatarModel.read(FileAccess.get_file_as_bytes(avatar_file("godette-0.x.vrm")))
		out.opened = AvatarScene.instance(AvatarScene.pack(model)) if model is AvatarModel else {"error": model})
	WorkerThreadPool.wait_for_task_completion(task)
	var opened: Dictionary = out.opened
	check(not opened.has("error"), "the core reads and opens a VRM on a worker: %s" % opened.get("error"))
	if opened.has("root"):
		var ev: AvatarEvaluator = opened.evaluator
		ev.evaluate(1.0 / 60.0, Transform3D.IDENTITY, [])
		ev.apply()
		(opened.root as Node).free()
	finish()
