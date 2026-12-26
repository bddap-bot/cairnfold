extends "res://../tests/support/suite.gd"

## Set AVATAR_IMPORT_FILE to exercise the same folder and player path with a fresh export.
var events: Array[Array] = []
var lock := Mutex.new()


func _record(operation: String) -> void:
	lock.lock()
	events.append([operation, OS.get_thread_caller_id(), WorkerThreadPool.get_caller_task_id()])
	lock.unlock()


func _run() -> void:
	var abandoned := Avatar.Worn.new()
	abandoned.packed = Avatar.built_in(0).packed
	var figure := Avatar.new()
	abandoned.prepared.append(figure)
	abandoned = null
	Avatar.reap(true)
	check(not is_instance_valid(figure), "discarding a superseded read frees its unused instance")
	boot_main()
	await process_frame
	await process_frame
	var source := OS.get_environment("AVATAR_IMPORT_FILE")
	var bytes := FileAccess.get_file_as_bytes(source if source != "" else Avatar.FIXTURE)
	var key := Session.sha256(bytes)
	var session := main.session
	var original := session.avatar
	session.folder = ProjectSettings.globalize_path("user://import-test")
	DirAccess.make_dir_recursive_absolute(session.folder)
	var file := FileAccess.open(session.folder.path_join("avatar.glb"), FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()
	await process_frame
	Avatar.on_import = _record
	var start := Time.get_ticks_usec()
	var last := start
	var longest := 0
	var worn := 0
	var frames := 0
	session._look_in_folder()
	check(session._scanning and session.worn_key != key, "scan returns before completion")
	while session._scanning or session._reading != "":
		await process_frame
		frames += 1
		var now := Time.get_ticks_usec()
		longest = maxi(longest, now - last)
		last = now
		if main.rig.body.source == key and worn == 0:
			worn = now - start
			check(main.rig.body.worn.prepared.is_empty(), "player and landing used both prepared instances")
	check(worn > 0 and session.worn_key == key, "the player wears the exported model")
	check(frames >= 2, "scan and import complete on separate frames")
	session.choose_avatar(original)
	await process_frame
	DirAccess.remove_absolute(session.folder.path_join("avatar.glb"))
	session.wear_file("avatar.glb")
	while session._reading != "":
		await process_frame
	check(session.worn_key == "", "a missing file cannot replace the built-in avatar")
	file = FileAccess.open(session.folder.path_join("new.glb"), FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()
	session._look_in_folder()
	session.choose_avatar(original)
	while session._scanning or session._reading != "":
		await process_frame
	Avatar.on_import = Callable()
	check(session.worn_key == "" and session.avatar == original, "manual selection during a scan wins")
	var counts := {}
	for event in events:
		print("import %s thread=%d task=%d" % event)
		check(event[1] != OS.get_main_thread_id() and event[2] < 0, "off the main thread and the pool's: " + str(event))
		counts[event[0]] = counts.get(event[0], 0) + 1
	for operation in ["list", "stat", "memory", "read", "convert", "pack", "decode", "read figure"]:
		check(counts.get(operation, 0) > 0, "observed " + operation)
	check(counts.get("instance", 0) == 2, "prepared the player and landing on the whole read only")
	print("import main=%d worn_us=%d longest_frame_us=%d frames=%d" % [OS.get_main_thread_id(), worn, longest, frames])
	main.queue_free()
	await process_frame
	finish()
