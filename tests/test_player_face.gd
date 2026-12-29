extends "res://../tests/support/suite.gd"

const DT := 1.0 / 60.0
const PHONES := ["p", "f", "T", "t", "k", "tS", "s", "n", "3:", "A:", "E", "i:", "O:", "u:"]


func _run() -> void:
	var sounds := []
	for phone in PHONES:
		var file := ProjectSettings.globalize_path("user://phoneme.wav")
		var code := OS.execute("espeak-ng", ["-v", "en-us", "-s", "150", "-p", "60", "-w", file, "[[%s]]" % phone])
		check(code == 0, "synthesize " + phone)
		if code:
			finish()
			return
		var wave := AudioStreamWAV.load_from_file(file)
		DirAccess.remove_absolute(file)
		sounds.append(wave)
	var crimsom := "vis_char_001_fbx:blendShape1.vrc_v_%s"
	var vowels := {
		avatar_file("godette-0.x.vrm"): {"aa": "ah", "ee": "ee", "ih": "ih", "oh": "oh", "ou": "uu"},
		avatar_file("crimsom-1.0.vrm"): {"aa": crimsom % "aa", "ee": crimsom % "ee", "ih": crimsom % "ih", "oh": crimsom % "oh", "ou": crimsom % "ou"},
	}
	for path: String in [Avatar.FIXTURE] + vowels.keys():
		var a := Avatar.open(Avatar.read(FileAccess.get_file_as_bytes(path)), Color.WHITE)
		root.add_child(a)
		a.stand()
		a.evaluate(0.0)
		var packed := a.worn.packed
		var mouths: Array[String] = []
		for i in VISEMES.size():
			mouths.append(vowels[path].get(VOWELS[i], "") if path in vowels else packed.json.descriptor.lipSync.visemes[VISEMES[i]])
		var meshes := a._model.find_children("*", "MeshInstance3D", true, false)
		var mesh: MeshInstance3D = meshes[meshes.find_custom(func(m: MeshInstance3D) -> bool: return m.find_blend_shape_by_name(mouths[AA]) >= 0)]
		_speech(a, mesh, sounds, mouths)
		if path == Avatar.FIXTURE:
			_gestures(a, mesh)
		elif path.ends_with("godette-0.x.vrm"):
			_eyes(a, mesh)
		a.free()
	await _live_inputs()
	finish()


## Give the fixture an explicit release and instant transitions to exercise all seven completed poses.
func _live_inputs() -> void:
	var bytes := FileAccess.get_file_as_bytes(Avatar.FIXTURE)
	var doc := Glb.json(bytes)
	var model: Dictionary = doc.extensions.AW_avatar
	var controller: Dictionary = model.layers.fx.controller
	for key in ["Voice", "GestureRightWeight", "VelocityX", "VelocityY", "VelocityMagnitude", "AngularY"]:
		controller.parameters.append({"name": key, "default": {"float": 0}})
	controller.parameters.append({"name": "TrackingType", "default": {"int": 0}})
	controller.parameters.append({"name": "VRMode", "default": {"int": 0}})
	var machine: Dictionary = controller.layers[9].content.stateMachine
	for transition: Dictionary in machine.anyStateTransitions:
		transition.duration = {"fixed": 0}
	var states: Array = machine.stateMachines[0].states
	var neutral: Dictionary = model.clips[states[0].motion.clip].duplicate(true)
	for state: Dictionary in states.slice(1):
		var curve: Dictionary = model.clips[state.motion.clip].curves[0].duplicate(true)
		for key: Dictionary in curve.curve.keys:
			key.value = 0
		neutral.curves.append(curve)
	states[0].motion.clip = model.clips.size()
	model.clips.append(neutral)
	var a := Avatar.open(Avatar.read(Glb.pack(doc, Glb.bin(bytes))), Color.WHITE)
	var rig := Rig.new(Terrain.new())
	root.add_child(rig)
	rig.wear(a)
	rig.left.held_still = true
	rig.right.held_still = true
	rig.head.position.y = a.eye_height * 0.5
	rig.speech.viseme = 10
	rig.speech.voice = 0.42
	rig.right.curls.fill(0.8)
	var mesh: MeshInstance3D = a._model.get_node(a.worn.packed.renderers[0])
	for g in 7:
		for f in 5:
			rig.left.curls[f] = float(([31, 0, 29, 25, 13, 28, 30][g] & (1 << f)) != 0)
		rig.pose_body()
		for n in 10:
			a.evaluate(DT)
		var params := a.evaluator.parameters()
		check(is_equal_approx(params.Voice, 0.42) and params.Viseme == 10, "speech reaches the worn controller")
		check(params.Grounded == 1 and is_equal_approx(params.Upright, 0.5) and params.VRMode == 0, "height and floor")
		check(params.GestureRight == 1 and is_equal_approx(params.GestureRightWeight, 0.8), "analog fist")
		check(mesh.get_blend_shape_value(16 + g) > 0.99, "completed gesture %d" % g)
		rig.left.curls.fill(0.45)
		rig.pose_body()
		for n in 10:
			a.evaluate(DT)
		check(mesh.get_blend_shape_value(16 + g) == 0, "relaxing restores the face after gesture %d" % g)
	rig.left.held_still = false
	rig.right.held_still = false
	rig.position.y += 1.0
	rig.pose_body()
	for frame in 3:
		a.evaluate(DT)
	check(a.evaluator.parameters().Grounded == 0, "lift")
	check(a.evaluator.parameters().TrackingType == 3, "desktop humanoid")
	rig.head.position.y = a.eye_height
	rig.rotation.y = PI / 2.0
	rig.pose_body(DT)
	a.evaluate(DT)
	check(is_equal_approx(a.evaluator.parameters().AngularY, -PI / 2.0 / DT), "turn rate")
	for frame in 2:
		rig.ride(rig.basis * Vector3(1, 2, -3) * DT, 0.0)
		rig.pose_body(DT)
		a.evaluate(DT)
		var movement := a.evaluator.parameters()
		check(Vector3(movement.VelocityX, movement.VelocityY, movement.VelocityZ).is_equal_approx(Vector3(1, 2, 3)), "body-relative speed")
		check(is_equal_approx(movement.VelocityMagnitude, sqrt(14.0)) and is_zero_approx(movement.AngularY), "steady movement")
	rig.place(Vector3(3, 0, 1), 0.0)
	rig.pose_body(DT)
	a.evaluate(DT)
	check(is_zero_approx(a.evaluator.parameters().VelocityMagnitude), "teleport carries no velocity")
	await process_frame
	rig.pose_body(DT)
	a.evaluate(DT)
	check(is_zero_approx(a.evaluator.parameters().VelocityMagnitude), "refitting carries no velocity")
	for pose in ["sitting, hands forward", "back", "sitting on a ledge", "standing"]:
		a.posture.target = Posture.poses.find_custom(func(p: Dictionary) -> bool: return p.name == pose)
		rig.pose_body(DT)
		a.evaluate(DT)
		check(a.evaluator.parameters().Seated == float(pose in ["sitting, hands forward", "sitting on a ledge"]), "seat from " + pose)
	rig.free()


func _speech(a: Avatar, mesh: MeshInstance3D, sounds: Array, mouths: Array[String]) -> void:
	var speech := Speech.new()
	var capture := Take.new(null, speech)
	check(capture.process_priority < 0, "the microphone drains before pose")
	for i in sounds.size():
		var name := mouths[i]
		if name.is_empty():
			continue
		var shape := mesh.find_blend_shape_by_name(name)
		check(shape >= 0, "mouth shape " + name)
		var wave: AudioStreamWAV = sounds[i]
		var bytes := wave.data
		var onset := -1
		var delay := -1
		var hits := 0
		var frame := 0
		while frame < 24:
			var frames := PackedVector2Array()
			var end := roundi((frame + 1) * DT * wave.mix_rate)
			for n in range(roundi(frame * DT * wave.mix_rate), end):
				var sample := bytes.decode_s16(n * 2) / 32768.0 if n * 2 < bytes.size() else 0.0
				if onset < 0 and absf(sample) > 0.003:
					onset = n
				frames.append(Vector2.ONE * sample)
			capture.feed(frames, wave.mix_rate)
			a.speak(speech.viseme, speech.voice)
			a.evaluate(DT)
			if mesh.get_blend_shape_value(shape) > 0.99:
				hits += 1
			if onset >= 0 and delay < 0 and hits > 0:
				delay = frame + 1 - floori(onset / (DT * wave.mix_rate))
				check(speech.voice > 0.0 and speech.voice <= 1.0, "speech level")
				print("speech ", i + 1, " frames ", delay, " ms ", 1000.0 * (end - onset) / wave.mix_rate)
			frame += 1
		check(delay > 0 and delay <= 6, "phoneme %s selects its mouth in six frames, got %d" % [PHONES[i], delay])
		if i >= AA:
			check(hits >= 10, "sustained vowel " + name)
		var silence := PackedVector2Array()
		silence.resize(wave.mix_rate / 20)
		capture.feed(silence, wave.mix_rate)
		a.speak(speech.viseme, speech.voice)
		a.evaluate(DT)
		check(speech.voice == 0 and speech.viseme == 0 and mesh.get_blend_shape_value(shape) == 0, "silence releases " + name)
	speech.voice = 1.0
	speech.viseme = 11
	capture.notification(Node.NOTIFICATION_PAUSED)
	check(speech.voice == 0 and speech.viseme == 0, "pause silences the microphone")
	capture.free()


const VISEMES := ["PP", "FF", "TH", "DD", "kk", "CH", "SS", "nn", "RR", "aa", "E", "ih", "oh", "ou"]
## The VRM vowel each viseme is drawn with; the first two close the lips, which no vowel does.
const VOWELS := ["", "", "ih", "ih", "ih", "ou", "ee", "ih", "ou", "aa", "ee", "ih", "oh", "ou"]
const AA := 9


func _gestures(a: Avatar, mesh: MeshInstance3D) -> void:
	var fingers := PackedFloat32Array()
	fingers.resize(10)
	# M2 drives these shared shapes from the menu before the gesture sweep.
	a.menu.activate(a.menu.menu[6])
	var blend: Dictionary = a.menu.controls()[1]
	a.menu.activate(blend)
	for direction in [Vector2(0, 1), Vector2.RIGHT, Vector2(0, -1), Vector2.LEFT]:
		a.menu.puppet(blend, direction, 0.0)
		for n in 30:
			a.evaluate(DT)
	a.menu.puppet(blend, Vector2.ZERO, 0.0)
	a.menu.close()
	for n in 45:
		a.evaluate(DT)
	# The first release attenuates the third shape on successive frames. M2 retains
	# that product through the third hold and release (frames 2854 and 2899).
	const CARRIED := (5.0 / 6) * (4.0 / 6) * (3.0 / 6) * (2.0 / 6) * (1.0 / 6)
	var shapes := ["Fist", "Open", "Point", "Victory", "Rock", "Gun", "Thumbs"]
	for side in 2:
		for g in 7:
			for f in 5:
				fingers[side * 5 + f] = float(([31, 0, 29, 25, 13, 28, 30][g] & (1 << f)) != 0)
			a.curl(fingers, 1 << side)
			for n in 30:
				a.evaluate(DT)
			var params := a.evaluator.parameters()
			check(params[["GestureLeft", "GestureRight"][side]] == g + 1, "gesture " + shapes[g])
			var shape := mesh.find_blend_shape_by_name(shapes[g])
			var pending := g == 2 or g == 5
			var held := CARRIED if g == 2 else float(not pending)
			if side == 0:
				var state: String = "Gestures.Faces." + shapes[g]
				check(a.evaluator.states()["7:9:Gestures"] == ("Gestures.Faces.Neutral -> " if pending else "") + state, state)
				check(is_equal_approx(mesh.get_blend_shape_value(shape), held), "authored " + shapes[g])
			a.curl(fingers, 0)
			for n in 45:
				a.evaluate(DT)
			check(a.evaluator.states()["7:9:Gestures"] == "Gestures.Faces.Neutral", "release " + shapes[g])
			if side == 0:
				# Unity keeps the last sample of the six-frame fade on these shared targets.
				var rest := held if pending else 1.0 / 6.0
				check(is_equal_approx(mesh.get_blend_shape_value(shape), rest), "reference neutral after " + shapes[g])


func _eyes(a: Avatar, mesh: MeshInstance3D) -> void:
	for dir in [Vector3.LEFT, Vector3.RIGHT, Vector3.UP, Vector3.DOWN, Vector3.FORWARD]:
		a.pose(a.eyes, a.hands[0], a.hands[1], dir)
		a.evaluate(DT)
		for i in 4:
			var shape := mesh.find_blend_shape_by_name(["look_left", "look_right", "look_up", "look_down"][i])
			check(is_equal_approx(mesh.get_blend_shape_value(shape), float(dir == [Vector3.LEFT, Vector3.RIGHT, Vector3.UP, Vector3.DOWN][i])), "gaze " + str(dir))
	var shut := false
	var released := false
	for n in 260:
		a.evaluate(DT)
		var left := mesh.get_blend_shape_value(mesh.find_blend_shape_by_name("blink_left"))
		var right := mesh.get_blend_shape_value(mesh.find_blend_shape_by_name("blink_right"))
		shut = shut or (left > 0.95 and right > 0.95)
		released = released or (shut and left == 0 and right == 0)
	check(released, "both lids shut and reopen")
