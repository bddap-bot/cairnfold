extends "res://../tests/support/suite.gd"

const TAIL := 4


func _fixture(from: String) -> Avatar:
	return Avatar.open(Avatar.read(FileAccess.get_file_as_bytes(Avatar.FIXTURE)), Color.WHITE, from)


func _run() -> void:
	boot_main()
	await frames(3)
	var session := main.session
	var mine := session.multiplayer.get_unique_id()
	var body := _fixture("wearer")
	main.rig.wear(body)
	for h in main.rig.hands:
		h.held_still = true
		h.tool = Hand.Tool.NONE
		h.global_position = main.rig.head.global_position + Vector3.BACK * 1.5
	await frames(60)
	var node := body.evaluator.physbone_bones(TAIL)[-1]
	var hand := main.rig.right
	var rest := body.tip(TAIL)
	var palm := Transform3D(Basis.IDENTITY, rest + Vector3(0.025, 0, 0.14))
	var joints := HandShape.make(palm, false, "")
	var index: int = HandShape.TIPS.index
	for tip: int in HandShape.TIPS.values():
		var x := joints[tip].origin.x - palm.origin.x
		joints[tip - 3].origin = palm * Vector3(x, 0, -0.045)
		joints[tip - 2].origin = palm * Vector3(x, 0, -0.085)
		joints[tip - 1].origin = palm * Vector3(x, 0, -0.11)
		joints[tip].origin = palm * Vector3(x, 0, -0.09)
	Hand.injected_joints[hand.tracker] = joints
	await frames(10)
	check(hand.bare and body.tip(TAIL).distance_to(rest) < 0.005, "the hand with its index drawn back misses")
	for i in 15:
		joints[index].origin = rest + Vector3(0.05 - 0.005 * i, 0, 0)
		await frames(2)
	var pushed := body.tip(TAIL).distance_to(rest)
	print("poke: index displacement %.4f m, palm distance %.4f m" % [pushed, hand.global_position.distance_to(rest)])
	check(hand.global_position.distance_to(rest) > 0.12 and pushed > 0.03, "the index alone pushes the tip %.3f m" % pushed)
	joints[index].origin = palm.origin
	await frames(90)
	for f in ["middle", "ring", "little"]:
		joints[HandShape.TIPS[f]].origin = palm.origin
	joints[index].origin = body.tip(TAIL)
	await frames(2)
	var held: Array = body.holders.get(TAIL, [])
	check(held.size() == 5 and held.slice(0, 4) == [mine, 1, node, 2], "closing the other fingers grips at the index: %s" % [held])
	joints[index].origin += Vector3.RIGHT * 0.06
	await frames(20)
	print("poke: index grip error %.4f m" % body.tip(TAIL).distance_to(joints[index].origin))
	check(body.tip(TAIL).distance_to(joints[index].origin) < 0.01, "the held tip follows the index with a stationary palm")
	Hand.injected_joints.erase(hand.tracker)
	await frames(3)
	check(body.holders.is_empty() and body.capsules[1].is_empty(), "tracking loss releases and restores the controller")

	await frames(90)
	var fist := joints.duplicate()
	# Mean knuckle x is 8.75 mm. The centre is 85% of the way there from the wrist.
	var centre: Vector3 = fist[HandShape.WRIST].origin.lerp(palm * Vector3(0.00875, 0, -0.045), 0.85)
	var shift := body.tip(TAIL) - centre
	for i in fist.size():
		fist[i].origin += shift
	fist[index].origin = fist[HandShape.PALM].origin
	Hand.injected_joints[hand.tracker] = fist
	await frames(2)
	held = body.holders.get(TAIL, [])
	check(held.size() == 5 and held.slice(0, 4) == [mine, 1, node, 0], "the palm grips at its centre")
	Hand.injected_joints.erase(hand.tracker)
	await frames(3)

	var peer := _fixture("peer")
	main.add_child(peer)
	session.avatars[0] = peer
	var far := Transform3D(Basis.IDENTITY, palm.origin + Vector3.RIGHT)
	peer.pose(main.rig.head.global_transform, far, far)
	await frames(90)
	# A reliable press arrives before the peer's next pose. The midpoint touches, both endpoints miss.
	var shape := HandShape.capsules(joints)
	var at := body.tip(TAIL)
	shape[2] = Vector4(at.x, at.y, at.z + 0.05, 0.01)
	shape[3] = Vector4(at.x, at.y, at.z - 0.05, 0.01)
	var malformed := shape.duplicate()
	malformed[3].x = NAN
	session._grab_physbone(1, TAIL, false, palm.origin, malformed)
	check(body.holders.is_empty() and peer.capsules[1].is_empty(), "a nonfinite endpoint is refused")
	session._grab_physbone(1, TAIL, false, palm.origin, shape)
	held = body.holders.get(TAIL, [])
	check(held.size() == 5 and held.slice(0, 4) == [0, 1, node, 2] and is_equal_approx(held[4], 0.5), "the owner accepts a grip halfway along the incoming index")
	session._pose(far, far, palm, Vector3.FORWARD, {TAIL: [0, 1, node, 10, 0.5]})
	check(peer.holders.is_empty() and peer.capsules[1] == shape, "an invalid grip anchor rejects the pose")
	await frames(2)
	shape = shape.duplicate()
	shape[3].x += 0.08
	session._pose(far, far, palm, Vector3.FORWARD, {}, PackedFloat32Array(), Transform3D(), Transform3D(), 3, 0, 0.0, false, false, PackedInt32Array(), PackedVector4Array(), shape)
	session._targets.erase(0)
	await frames(20)
	print("poke: peer midpoint error %.4f m" % body.tip(TAIL).distance_to(at + Vector3.RIGHT * 0.04))
	check(body.tip(TAIL).distance_to(at + Vector3.RIGHT * 0.04) < 0.01, "the owner follows the midpoint of a peer's moving index")
	session.avatars.erase(0)
	peer.queue_free()
	await frames(2)
	finish()
