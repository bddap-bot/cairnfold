extends "res://../tests/support/booted.gd"

## A file that does not read reaches the step as a null read, as one too heavy to read does.


func _run() -> void:
	var path := ProjectSettings.globalize_path("user://refused.vrm")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer("not a VRM".to_utf8_buffer())
	f.close()
	var driver := await play([{"op": "figures", "file": path, "spots": [[6, 6], [10, 2], [14, -2]]}])
	var stood := main.get_children().filter(func(n: Node) -> bool: return n is Avatar and n != main.rig.body)
	check(stood.size() == 3, "the step stands its three figures: %d" % stood.size())
	check(stood.all(func(a: Avatar) -> bool: return a.source == "" and a.worn == Avatar.built_in(0)), "each stands as a built-in avatar")
	# A queued free keeps the figure in the scene till the frame ends, and then takes the main thread tens of milliseconds.
	var was := driver._stood[0]
	driver._restand(0, null)
	check(not _in_scene(was), "a figure stood again has left the scene at once")
	stood = driver._stood.duplicate()
	driver._files = not main.quality.files()
	driver._process(0.0)
	check(not stood.any(_in_scene), "figures stood again as the ladder draws files or not have the old ones leave at once")
	stood = driver._stood.duplicate()
	driver._figures({"spots": []})
	check(not stood.any(_in_scene), "the step has those before it leave at once")
	finish()


func _in_scene(a: Avatar) -> bool:
	return main.get_children().has(a)
