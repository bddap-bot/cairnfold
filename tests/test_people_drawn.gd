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
	var q := main.quality
	session.refuse("file", true)
	check(not (session.avatars[7] as Avatar).stand_in, "a figure not the one measured stays drawn")
	q.people._files["file#plain"] = priced(Vector2(2.0, 3.0), false)
	q.people._files["file#plain#own"] = priced(Vector2(4.0, 5.0), false)
	(q.people._files["file#plain"] as Quality.People.File).hold(Vector2(1.0, 1.0))
	(q.people._files["file#plain#own"] as Quality.People.File).hold(Vector2(1.0, 1.0))
	var said: Array = main.metrics.context.call().avatars.filter(func(d: Dictionary) -> bool: return d.file == "file")
	check(said.size() == 1 and said[0].held_out.size() == 1 and said[0].held_out[0][1] == 2.0, "the metrics name what holds another player's file out, not its wearer's own body: %s" % [said])
	q.people._files.clear()
	var stands := (session.avatars[7] as Avatar)
	q.budget_ms = 1000.0 / 72.0
	q.people.trial = null
	for i in Quality.People.FRAMES * 2:
		q.people.measure(Vector2(2.0, 2.0))
	stands.global_position = Vector3(500, 0, 0)
	session._way(7, "file")
	check(q.people.trial != null and q.people.trial.width < 0.1, "a player far off is offered their file at the width they stand at: %s" % (q.people.trial.width if q.people.trial != null else -1.0))
	q.people.trial = null
	q.people._files.clear()
	session._files = not q.files()
	session._process(0.0)
	check(q.people.trial != null and q.people.trial.width < 0.1, "and as files are drawn again: %s" % (q.people.trial.width if q.people.trial != null else -1.0))
	q.people.trial = null
	q.people._files.clear()
	q.budget_ms = 0.0
	await _the_file_that_frees_enough_is_taken_back(file)
	await _its_wearers_own_body_is_drawn_as_dear_as_it_is_priced(file)
	finish()


func _the_file_that_frees_enough_is_taken_back(file: Avatar.Worn) -> void:
	var session := main.session
	var q := main.quality
	var pace := q._pace
	q._pace = func() -> float: return 72.0
	q.budget_ms = 1000.0 / 72.0
	q._warm = Quality.WARMUP_S + 1.0
	q._primed = q._priming.size() * Quality.PRIME_FRAMES
	q.covered = func() -> bool: return false
	var line := q.budget_ms * Quality.Governor.LINE * Quality.People.MAIN
	var ids := [7, 8, 9, 10]
	for id: int in ids:
		session._looks[id] = [1, Color.GREEN]
		session._wearing[id] = "file%d" % id
		session._scenes["file%d" % id] = file
		session._dress(id, file, "file%d" % id, Avatar.ways(file, "file%d" % id)[0])
	var drawn := func() -> Array: return ids.map(func(id: int) -> bool: return not (session.avatars[id] as Avatar).stand_in)
	q.people = Quality.People.new()
	q.people.refused.connect(session.refuse)
	q.people.reopened.connect(session.reoffer)
	q.people._files = {"file7": priced(Vector2(3.0, 0.2)), "file8": priced(Vector2(0.5, 2.0)), "file9": priced(Vector2(0.5, 3.0)), "file10": priced(Vector2(0.5, 0.3))}
	var play := func(work: float, frames: int) -> void:
		for i in frames:
			q.frame(3.0 + 0.001 * (i % 2), 1.0 / 72.0, work)
	play.call(line - 0.1, Quality.People.PAST * 2)
	check(drawn.call() == [true, true, true, true], "under the main thread's line every file stays drawn")
	play.call(line + 0.1, Quality.People.PAST / 3)
	check(drawn.call() == [true, true, true, true], "and through a second past it")
	play.call(line + 0.1, Quality.People.PAST)
	check(drawn.call() == [true, false, true, true], "once it stays past, the cheapest that brings it under is taken back: %s" % q.people.why)
	play.call(line - 2.2, Quality.People.FRAMES * (Quality.People.RETRY_MAX - 3))
	check(drawn.call() == [true, false, true, true] and q.people.trial == null and not q.people._files.has("file8#plain"), "no way of it is offered for the %d offers after, though the headroom nearly holds it: %s" % [Quality.People.RETRY_MAX, q.people.why])
	await until(func() -> bool:
		play.call(line - 2.3, Quality.People.FRAMES + 1)
		return drawn.call() == [true, true, true, true] and q.people.trial == null, "then it is measured and drawn again where it fits")
	play.call(line + 4.0, Quality.People.PAST)
	check(drawn.call() == [true, true, false, true], "where no one file frees enough, the one that frees the most is: %s" % q.people.why)
	# Two wear "file7", 1.2 ms each, and no one figure frees 2 ms but this player's own.
	for own: bool in [false, true]:
		q.people = Quality.People.new()
		q.people._files = {"file7": priced(Vector2(0.5, 1.2)), "file9": priced(Vector2(0.5, 1.5)), "mine#own": priced(Vector2(0.5, 2.3))}
		var taken := []
		q.people.refused.connect(func(key: String, _tried: bool) -> void: taken.append(key))
		for id: int in ids:
			var key: String = {7: "file7", 8: "file7", 9: "file9"}.get(id, "")
			session._scenes[key] = file
			session._dress(id, file if key != "" else Avatar.built_in(1), key, Avatar.ways(file, key)[0] if key != "" else null)
		var was := q.own
		var mine := Avatar.drawn(file, Color.WHITE, "mine", Avatar.ways(file, "mine", true)[0]) if own else null
		q.own = mine
		q._take_back(2.0)
		check(taken == ["mine#own" if own else "file7"], "a file's figures count together%s: %s" % [", and the wearer's own body too" if own else "", taken])
		q.own = was
		if mine != null:
			mine.free()
	q.people = Quality.People.new()
	q.people._files = {"mine#own": priced(Vector2(0.5, 0.5))}
	for i in Quality.People.FRAMES:
		q.people.measure(Vector2(2.0, 2.0))
	check(q.own_way(file, "mine") != null, "the wearer's own body that fits is drawn")
	q.people._files["mine#own"].taken_back = 1
	check(q.own_way(file, "mine") == null, "but not while it is taken back")
	for id: int in ids:
		session._dress(id, Avatar.built_in(1), "", null)
	q.people = Quality.People.new()
	q.people.refused.connect(session.refuse)
	q.people.reopened.connect(session.reoffer)
	q._pace = pace
	q.budget_ms = 0.0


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
			figure.free()
		file.prepared.clear()
	main.session.put_on(file, "mine", PackedByteArray(), 0, Color.WHITE)
	check(q.own == main.rig.body, "the body put on is the one judged by its main-thread time")
	q.budget_ms = 1000.0 / 72.0
	for i in Quality.People.FRAMES * 2:
		q.people.measure(Vector2(2.0, 2.0))
	q.people._files = {"mine#own": priced(Vector2(20.0, 0.0), false), "mine#plain#own": priced(Vector2(0.5, 0.5))}
	unbuilt.call()
	main.session.refuse("mine#own")
	check(main.rig.body.stand_in, "a refused body is gone at once, a built-in standing until the next way's figures are built")
	check(q.people._let_in.is_empty(), "taking no headroom from others meanwhile")
	await until(func() -> bool: return body.call() == "mine#plain#own", "the next way is drawn once they are")
	q.people._files["mine#own"] = priced(Vector2(1.0, 1.0))
	unbuilt.call()
	main.session.reoffer()
	check(body.call() == "mine#plain#own", "a body that fits stays while a dearer way's figures are built")
	await until(func() -> bool: return body.call() == "mine#own", "and is drawn that way once they are")
	check(q.own == main.rig.body, "and the body drawn is the one judged")
	var waits := priced(Vector2(0.5, 0.5), false)
	waits.reads_off(Vector2(0.5, 0.5), 0.5, 1.0, 0, true)
	q.people._files["theirs"] = waits
	file.fallback = null
	q.people.trial = null
	for i in Quality.People.FRAMES * 2:
		waits.offered = q.people._round
		q.people.measure(Vector2(2.0, 9.8))
	check(main.rig.body.stand_in, "and gives way to a player whose file waits for the main thread's time it takes: %s" % q.people.why)
	check(q.people._files["mine#own"].sits > 0, "not to again at once")
	q.budget_ms = 0.0


func priced(ms: Vector2, fitted := true) -> Quality.People.File:
	var f := Quality.People.File.new()
	f.reads(ms, 1.0, 0, Quality.People.Read.OFF_VIEW)
	f.fitted = fitted
	f.held = not fitted
	return f
