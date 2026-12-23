extends "res://../tests/support/booted.gd"


func _run() -> void:
	await frames(3)
	var session := main.session
	var file := Avatar.read(FileAccess.get_file_as_bytes(avatar_file("crimsom-1.0.vrm")))
	session._looks[7] = [1, Color.GREEN]
	session._wearing[7] = "file"
	session._scenes["file"] = file
	session._dress(7, file, "file", Avatar.ways(file, "file")[0])
	var eyes := Transform3D(Basis.IDENTITY, Vector3(1, 1.5, 2))
	(session.avatars[7] as Avatar).pose(eyes, eyes.translated(Vector3(-0.3, -0.5, -0.2)), eyes.translated(Vector3(0.3, -0.5, -0.2)))
	await frames(2)
	check((session.avatars[7] as Avatar).worn == file, "a player in their own file stands in it at a step that draws files")
	main.quality.pin = Quality.ladder.size() - 1
	await frames(2)
	var a: Avatar = session.avatars[7]
	check(a.worn == Avatar.built_in(1) and a.tint == file.colour and a.source == "file", "at a step that draws none they stand as their built-in body in the file's colour")
	check(a.eyes.origin.is_equal_approx(eyes.origin), "posed where they stood")
	main.quality.pin = Quality.ladder.size() - 2
	await frames(2)
	check((session.avatars[7] as Avatar).worn == file, "and in their file again once the step draws files")
	session.refuse("file")
	check((session.avatars[7] as Avatar).stand_in, "a file its frames price past the headroom stands as the built-in body")
	session.refuse("other")
	session.reoffer()
	check(not (session.avatars[7] as Avatar).stand_in and (session.avatars[7] as Avatar).eyes.origin.is_equal_approx(eyes.origin), "offered again where the headroom lets it in, it is drawn whole where it stood")
	session._dress(7, file, "file", Avatar.ways(file, "file")[1])
	session.refuse("file")
	check((session.avatars[7] as Avatar).way.key == "file#plain", "a figure drawn plain stands while only its whole way is refused")
	session.refuse("file#plain")
	check((session.avatars[7] as Avatar).stand_in, "and stands in once its plain way is")
	session._dress(7, file, "file", Avatar.ways(file, "file")[1])
	session.reoffer()
	check((session.avatars[7] as Avatar).way.key == "file", "a figure drawn plain is drawn whole where the headroom lets that in")
	await _its_wearers_own_body_is_drawn_as_dear_as_it_is_priced(file)
	finish()


func _its_wearers_own_body_is_drawn_as_dear_as_it_is_priced(file: Avatar.Worn) -> void:
	var session := main.session
	var rig := main.rig
	session.put_on(file, "mine", PackedByteArray(), 0, Color.WHITE)
	var whole := rig.body
	check(whole.worn == file and whole.way.own and is_equal_approx(rig._eye_height, whole.eye_height), "the wearer's own file is worn at once, the world fitted to its eyes")
	check(whole.find_children("*", "MeshInstance3D", true, false).all(func(mi: MeshInstance3D) -> bool: return mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF), "casting no shadow")
	await until(func() -> bool: return rig._pending == null and rig._fade_t < 0.0, "the new fit lands")
	var scale := rig.world_scale
	rig._eye_height *= 1.2
	rig.right.close_wheel()
	main.quality.pin = Quality.ladder.size() - 1
	await frames(2)
	check(rig.body.stand_in and rig.body.source == "mine" and rig.body.eyes.origin.is_equal_approx(rig.head.global_position), "at a step that draws no files it stands as a built-in, posed where they are")
	main.quality.pin = Quality.ladder.size() - 2
	await frames(2)
	check(rig.body.worn == file and rig._pending == null and rig.world_scale == scale, "and in their file once the step draws them, cutting and rescaling nothing though the fit has drifted")
	file.fallback = Avatar.read(FileAccess.get_file_as_bytes(avatar_file("godette-0.x.vrm")))
	file.fallback.part = Avatar.FALLBACK
	rig.redraw(Avatar.drawn(file, Color.WHITE, "mine", Avatar.ways(file, "mine", true)[2]))
	check(rig.body.stand_in and rig._pending == null, "their creator's fallback stands in for it")
	session.reoffer()
	check(rig.body.worn == file, "until the headroom lets the file in again")
	session.put_on(null, "", PackedByteArray(), 1, Color.WHITE)
	check(rig.body.worn == Avatar.built_in(1) and rig.body.way == null and not rig.body.stand_in, "a built-in is worn as it is")
	await _its_wearers_own_body_waits_for_its_figures(file)


func _its_wearers_own_body_waits_for_its_figures(file: Avatar.Worn) -> void:
	var q := main.quality
	var body := func() -> String: return main.rig.body.way.key if main.rig.body.way != null else ""
	var unbuilt := func() -> void:
		for figure in file.prepared:
			figure.root.free()
		file.prepared.clear()
	main.session.put_on(file, "mine", PackedByteArray(), 0, Color.WHITE)
	q.budget_ms = 1000.0 / 72.0
	for i in Quality.People.FRAMES * 2:
		q.people.measure(Vector2(2.0, 2.0))
	q.people._floors = {"mine#own": Vector2(20.0, 0.0)}
	q.people._costs = {"mine#plain#own": Vector2(0.5, 0.5)}
	unbuilt.call()
	main.session.refuse("mine#own")
	check(main.rig.body.stand_in, "a refused body is gone at once, a built-in standing until the next way's figures are built")
	check(q.people._let_in.is_empty(), "taking no headroom from others meanwhile")
	await until(func() -> bool: return body.call() == "mine#plain#own", "the next way is drawn once they are")
	q.people._floors = {}
	q.people._costs["mine#own"] = Vector2(1.0, 1.0)
	unbuilt.call()
	main.session.reoffer()
	check(body.call() == "mine#plain#own", "a body that fits stays while a dearer way's figures are built")
	await until(func() -> bool: return body.call() == "mine#own", "and is drawn that way once they are")
	q.budget_ms = 0.0
