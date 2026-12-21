extends "res://../tests/support/suite.gd"


func _run() -> void:
	boot_main()
	await frames(3)
	var bytes := FileAccess.get_file_as_bytes(Avatar.FIXTURE)
	var doc := Glb.json(bytes)
	var receiver: Dictionary = doc.extensions.AW_avatar.contacts.receivers[0]
	receiver.collisionTags = ["Hand"]
	receiver.allowOthers = true
	receiver.allowSelf = false
	var body := Avatar.open(Avatar.read(Glb.pack(doc, Glb.bin(bytes))), Color.WHITE, "wearer")
	main.rig.wear(body)
	var session := main.session
	session._appear(0, Color.WHITE)
	var away := Transform3D(Basis.IDENTITY, main.rig.head.global_position + Vector3.RIGHT)
	var curls := PackedFloat32Array()
	curls.resize(10)
	session._pose(away, away, away, Vector3.FORWARD, {}, curls)
	await frames(30)
	var before: float = body.evaluator.parameters().Proximity
	var centre := body.at_node(receiver.node)
	var palm := Transform3D(Basis.IDENTITY, centre)
	var joints := HandShape.make(palm, false, "")
	for tip: int in HandShape.TIPS.values():
		var base := Vector3(joints[tip].origin.x, centre.y, centre.z)
		joints[tip - 3].origin = base + Vector3.FORWARD * 0.045
		joints[tip - 2].origin = base + Vector3.FORWARD * 0.085
		joints[tip - 1].origin = base + Vector3.FORWARD * 0.11
	var shape := HandShape.capsules(joints)
	session._pose(away, away, palm, Vector3.FORWARD, {}, curls, Transform3D(), Transform3D(), 3, 0, 0.0, false, false, PackedInt32Array(), PackedVector4Array(), shape)
	await frames(5)
	var touching: float = body.evaluator.parameters().Proximity
	session._pose(away, away, away, Vector3.FORWARD, {}, curls)
	await frames(10)
	var after: float = body.evaluator.parameters().Proximity
	print("peer palm proximity %.3f -> %.3f -> %.3f" % [before, touching, after])
	check(before == 0.0 and touching > 0.75 and after == 0.0, "the visitor's tracked palm drives the wearer's others-only Hand receiver")
	finish()
