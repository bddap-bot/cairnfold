extends "res://../tests/support/suite.gd"

## On Avatar.FIXTURE: its Antenna PhysBone refuses every hand, grab and collision alike; the rest admit the wearer and
## others. Its left hand carries a hand collider and its right none, so the right hand grabs without pushing.

const EAR := 0
const ANTENNA := 3
const TAIL := 4
const PEER := 42
## The fixture's left hand collider's centre, in its hand bone's space.
const COLLIDER := Vector3(0.05, 0, 0)
const PULL := Vector3(0.08, 0.07, 0)
## In front of the antenna, past the ears' reach.
const ASIDE := Vector3(0, 0, -0.1)
## A tip a hand pulls PULL away, or sweeps into, moves several centimetres; one the hand may not touch, none.
const MOVED := 0.03


func _fixture(from: String) -> Avatar:
	return Avatar.open(Avatar.read(FileAccess.get_file_as_bytes(Avatar.FIXTURE)), Color.WHITE, from)


## Built on a worker, away from its place, its springs hang where it then stands as they would where it was built.
func _a_figure_hangs_where_it_stands() -> void:
	var read := Avatar.read(FileAccess.get_file_as_bytes(Avatar.FIXTURE))
	var way := Avatar.Way.new("file", read, false)
	var tails: Array[Vector3] = []
	for at: Vector3 in [Vector3.ZERO, Vector3(20, 0, 5)]:
		while not read.ready(way):
			OS.delay_msec(1)
		var a := Avatar.open(read, Color.WHITE, "file", way)
		a.process_mode = Node.PROCESS_MODE_DISABLED
		root.add_child(a)
		a.position = at
		for i in 3:
			a.evaluate(1.0 / 72.0)
		tails.append(a.tip(TAIL) - at)
		a.free()
	check(tails[0].distance_to(tails[1]) < 0.01, "a figure's tail hangs alike where it was built and away from there: %s" % [tails])


## A restart runs two core frames, and its fingers are posed alike in both, on a file whose hips are its top node.
func _a_restart_keeps_its_fingers() -> void:
	var rooted := 0
	for file: String in [Avatar.FIXTURE] + Array(DirAccess.get_files_at(avatar_file())).filter(func(f: String) -> bool: return f.ends_with(".vrm") or f.ends_with(".glb")).map(func(f: String) -> String: return avatar_file(f)):
		var a := Avatar.open(Avatar.read(FileAccess.get_file_as_bytes(file)), Color.WHITE)
		if a._fingers[0].is_empty():
			a.free()
			continue
		a.process_mode = Node.PROCESS_MODE_DISABLED
		root.add_child(a)
		var eyes := Transform3D(Basis.IDENTITY, Vector3(5, a.eye_height, 3))
		a.pose(eyes, eyes * Transform3D(Basis.IDENTITY, Vector3(-0.3, -0.4, -0.3)), eyes * Transform3D(Basis.IDENTITY, Vector3(0.3, -0.4, -0.3)))
		a.evaluate(1.0 / 72.0)
		var finger: int = a._fingers[0][0][0]
		var held := a._skeleton.get_bone_pose(finger)
		a.restart = true
		a.evaluate(1.0 / 72.0)
		var then := a._skeleton.get_bone_pose(finger)
		check(then.is_equal_approx(held), "%s: a restart leaves a finger as it was: %s, %s" % [file.get_file(), held, then])
		rooted += int(a._root_joint != null)
		a.free()
	check(rooted > 0, "one of them has its hips as its top node")


func _run() -> void:
	_a_figure_hangs_where_it_stands()
	_a_restart_keeps_its_fingers()
	boot_main()
	await frames(3)
	var session := main.session
	var mine := session.multiplayer.get_unique_id()
	var body := _fixture("wearer")
	main.rig.wear(body)
	await frames(1)
	var worn_at := body.global_transform.affine_inverse() * body.tip(TAIL)
	await frames(90)
	var hangs := body.global_transform.affine_inverse() * body.tip(TAIL)
	check(worn_at.distance_to(hangs) < 0.15, "a body put on has its tail where it stands, %.3f m from where it hangs" % worn_at.distance_to(hangs))
	var json: Array = body.worn.packed.json.physbones
	check(not (json[ANTENNA].grabbing.allowSelf or json[ANTENNA].grabbing.allowOthers or json[ANTENNA].collision.allowSelf or json[ANTENNA].collision.allowOthers), "the fixture's antenna refuses every hand")
	check([EAR, TAIL].all(func(p: int) -> bool: return json[p].grabbing.allowSelf and json[p].grabbing.allowOthers and json[p].collision.allowSelf and json[p].collision.allowOthers), "the fixture's ear and tail admit every hand")
	var left := main.rig.left
	var right := main.rig.right
	for h in main.rig.hands:
		h.held_still = true
		h.tool = Hand.Tool.NONE
	var away := main.rig.head.global_position + Vector3(0, 0, 1.5)
	left.global_position = away
	right.global_position = away
	await frames(60)
	var key := Controls.key("grab", "right_hand")
	var chain := body.evaluator.physbone_bones(TAIL)
	var rest := body.tip(TAIL)
	right.global_position = rest
	Buttons.injected[key] = true
	await frames(3)
	check(body.holders.get(TAIL) == [mine, 1, chain[-1]], "the wearer's grip takes the tail: %s" % body.holders)
	check(right.taken(), "a PhysBone grip takes the hand before its tools")
	right.global_position += PULL
	await frames(40)
	var pulled := body.tip(TAIL).distance_to(rest)
	check(pulled > MOVED * 2, "the wearer's hand pulls the tail's tip %.3f m of %.3f" % [pulled, PULL.length()])
	Buttons.injected.erase(key)
	right.global_position = away
	await frames(3)
	check(body.holders.is_empty(), "letting go clears the hold: %s" % body.holders)
	await frames(90)
	check(body.tip(TAIL).distance_to(rest) < 0.01, "the tail swings back to %.3f m of its rest" % body.tip(TAIL).distance_to(rest))
	var middle := chain[2]
	right.global_position = body.at_node(middle)
	check(right.global_position.distance_to(body.tip(TAIL)) > 0.2, "the middle is beyond both tip grab radii")
	Buttons.injected[key] = true
	await frames(3)
	check(body.holders.get(TAIL) == [mine, 1, middle], "a grip halfway along the tail takes it")
	right.global_position += PULL
	await frames(4)
	var offset := body.tip(TAIL) - body.at_node(middle)
	check(body.at_node(middle).distance_to(right.global_position) < 0.005, "the middle bone follows the pull")
	await frames(36)
	check(body.at_node(middle).distance_to(right.global_position) < 0.005, "the middle bone stays in the hand")
	check(offset.distance_to(body.tip(TAIL) - body.at_node(middle)) > MOVED, "the free end swings relative to the held bone")
	Buttons.injected.erase(key)
	right.global_position = away
	await frames(90)
	var trigger := Controls.key("tool", "right_hand")
	right.global_position = body.tip(TAIL)
	Buttons.injected[key] = true
	await frames(3)
	right.global_position += PULL
	await frames(40)
	var posed := body.tip(TAIL)
	Buttons.injected[trigger] = true
	Buttons.injected.erase(key)
	await frames(2)
	Buttons.injected.erase(trigger)
	right.global_position = away
	await frames(90)
	check(body.holders.is_empty() and posed.distance_to(rest) > MOVED and body.tip(TAIL).distance_to(posed) < 0.01, "releasing with the trigger holds the pose")
	right.global_position = body.tip(TAIL)
	Buttons.injected[key] = true
	await frames(3)
	Buttons.injected.erase(key)
	right.global_position = away
	await frames(90)
	check(body.tip(TAIL).distance_to(rest) < 0.01, "gripping again and releasing clears the pose")
	right.global_position = body.tip(ANTENNA) + ASIDE
	var nearest := range(body.physbone_count()).map(func(p: int) -> float: return body.tip(p).distance_to(right.global_position))
	check(nearest.min() == nearest[ANTENNA] and nearest[ANTENNA] < 0.12, "the hand is nearest the antenna, within reach: %s" % [nearest])
	Buttons.injected[key] = true
	await frames(3)
	check(body.holders.is_empty(), "the antenna refuses the wearer's grip: %s" % body.holders)
	Buttons.injected.erase(key)
	right.global_position = away
	await frames(3)
	var peer := _fixture("peer")
	main.add_child(peer)
	session.avatars[PEER] = peer
	var eyes := Transform3D(Basis.IDENTITY, main.rig.head.global_position + Vector3(0.3, 0, 0))
	var far := Transform3D(Basis.IDENTITY, eyes.origin + Vector3(1, 0, 0))
	rest = body.tip(TAIL)
	var grasp := Transform3D(Basis.IDENTITY, rest)
	peer.pose(eyes, far, grasp)
	await frames(2)
	session._hold_physbone(PEER, 1, TAIL)
	check(body.holders.get(TAIL) == [PEER, 1, chain[-1]], "the owner gives the tail to another player's hand at it: %s" % body.holders)
	await frames(2)
	grasp.origin += PULL
	peer.pose(eyes, far, grasp)
	await frames(40)
	pulled = body.tip(TAIL).distance_to(rest)
	check(pulled > MOVED * 2, "another player's hand pulls the wearer's tail tip %.3f m of %.3f" % [pulled, PULL.length()])
	session._hold_physbone(PEER, 1, -1)
	check(body.holders.is_empty(), "another player's release clears the hold: %s" % body.holders)
	peer.pose(eyes, far, far)
	await frames(90)
	grasp.origin = body.at_node(chain[1])
	peer.pose(eyes, far, grasp)
	session._hold_physbone(PEER, 1, TAIL)
	check(body.holders.get(TAIL) == [PEER, 1, chain[1]], "a visitor can take the first movable bone")
	session._hold_physbone(PEER, 1, -1)
	grasp.origin = rest + Vector3(4, 0, 0)
	peer.pose(eyes, far, grasp)
	await frames(2)
	session._hold_physbone(PEER, 1, TAIL)
	check(body.holders.is_empty(), "the owner refuses a hand 4 m from the tail: %s" % body.holders)
	rest = body.tip(ANTENNA)
	grasp.origin = rest
	peer.pose(eyes, far, grasp)
	await frames(2)
	session._hold_physbone(PEER, 1, ANTENNA)
	check(body.holders.is_empty(), "the owner refuses another player's hand at the antenna: %s" % body.holders)
	peer.pose(eyes, far, far)
	await frames(60)
	var peer_hand := func(centre: Vector3) -> void:
		var hand := Transform3D(Basis.IDENTITY, centre)
		hand.origin -= peer.bone("leftHand") * COLLIDER - peer.hands[0].origin
		peer.pose(eyes, hand, far)
	for physbone: int in [TAIL, ANTENNA]:
		rest = body.tip(physbone)
		await _sweep(peer_hand, rest)
		var pushed := body.tip(physbone).distance_to(rest)
		if physbone == TAIL:
			check(pushed > MOVED, "another player's hand pushes the tail's tip %.3f m" % pushed)
		else:
			check(pushed < 0.005, "another player's hand passes through the antenna, moving its tip %.3f m" % pushed)
		peer.pose(eyes, far, far)
		await frames(90)
	var own_hand := func(centre: Vector3) -> void: left.global_position += centre - body.bone("leftHand") * COLLIDER
	for physbone: int in [EAR, ANTENNA]:
		rest = body.tip(physbone)
		await _sweep(own_hand, rest)
		var pushed := body.tip(physbone).distance_to(rest)
		if physbone == EAR:
			check(pushed > MOVED, "the wearer's own hand pushes the ear's tip %.3f m" % pushed)
		else:
			check(pushed < 0.005, "the wearer's own hand passes through the antenna, moving its tip %.3f m" % pushed)
		left.global_position = away
		await frames(90)
	session.avatars.erase(PEER)
	session.avatars[0] = peer
	rest = peer.tip(TAIL)
	grasp.origin = rest
	peer.pose(eyes, far, grasp)
	await frames(2)
	session._pose(eyes, far, grasp, Vector3.FORWARD, {TAIL: [0, 1, chain[-1]]})
	session._targets.erase(0)
	check(peer.holders.get(TAIL) == [0, 1, chain[-1]], "a pose streams who holds its avatar's tail: %s" % peer.holders)
	await frames(2)
	grasp.origin += PULL
	peer.pose(eyes, far, grasp)
	await frames(40)
	pulled = peer.tip(TAIL).distance_to(rest)
	check(pulled > MOVED * 2, "this client moves another avatar's tail with the hand its pose says holds it, %.3f m of %.3f" % [pulled, PULL.length()])
	session._pose(eyes, far, grasp, Vector3.FORWARD, {peer.physbone_count(): [0, 1, chain[-1]]})
	session._targets.erase(0)
	check(peer.holders.get(TAIL) == [0, 1, chain[-1]], "a pose naming a PhysBone its avatar lacks is refused whole: %s" % peer.holders)
	for invalid in [chain[0], peer.evaluator.physbone_bones(EAR)[1]]:
		session._pose(eyes, far, grasp, Vector3.FORWARD, {TAIL: [0, 1, invalid]})
		check(peer.holders.get(TAIL) == [0, 1, chain[-1]], "a grip on the root or another chain is refused")
	posed = peer.tip(TAIL)
	session._pose(eyes, far, grasp, Vector3.FORWARD, {}, PackedFloat32Array(), Transform3D.IDENTITY, Transform3D.IDENTITY, 3, 0, 0.0, false, false, PackedInt32Array([TAIL]))
	session._targets.erase(0)
	await frames(60)
	check(peer.holders.is_empty() and peer.tip(TAIL).distance_to(posed) < 0.01, "a remote pose request holds the released tip")
	grasp.origin = peer.at_node(middle)
	peer.pose(eyes, far, grasp)
	session._pose(eyes, far, grasp, Vector3.FORWARD, {TAIL: [0, 1, middle]})
	session._targets.erase(0)
	await frames(3)
	grasp.origin += PULL
	peer.pose(eyes, far, grasp)
	await frames(40)
	check(peer.at_node(middle).distance_to(grasp.origin) < 0.005, "the peer's selected middle bone follows its hand")
	peer.stand_in = true
	session._pose(eyes, far, grasp, Vector3.FORWARD, {}, PackedFloat32Array(), Transform3D.IDENTITY, Transform3D.IDENTITY, 3, 0, 0.0, false, false, PackedInt32Array([peer.physbone_count()]))
	check(session._targets.has(0) and peer.pose_requests.is_empty(), "a stand-in still follows tracking when the real avatar is posed")
	session._targets.erase(0)
	session.avatars.erase(0)
	peer.queue_free()
	await frames(2)
	finish()


## Sweeps a hand collider's centre, as `place` puts it, in from the side to a centimetre short of `at`: one dropped
## onto a bone's tip pushes it along the bone, which keeps its length.
func _sweep(place: Callable, at: Vector3) -> void:
	for i in 13:
		place.call(at + Vector3(0.13 - 0.01 * i, 0, 0))
		await frames(2)
	await frames(20)
