extends "res://../tests/support/suite.gd"

## How far the stress village's wings stand off their houses' middles (`Driver._village`, step * 0.2), and a margin.
const WING_OFF := 1.5


func _run() -> void:
	_along_stairs_and_landings()
	_joins()
	_loop()
	_train()
	_pace()
	_commands()
	_tub()
	boot_main()
	await process_frame
	main.world.limit = INF
	await _set_and_ride()
	await _joined_trains()
	await _flipped_mid_ride()
	await _demo()
	await _stress()
	finish()


static func _stairs(a: Vector3, b: Vector3, width := 1.2, sag := 0.0) -> Dictionary:
	return {"a": a, "b": b, "width": width, "sag": sag, "rail": "wood", "seed": 3, "paint": Palette.plain(), "on": PackedInt32Array(), "carts": 0, "train_at": 0.0}


static func _lines(builds: Dictionary) -> Dictionary:
	var lines := {}
	for id: int in builds:
		var l := StairLayout.new()
		l.build(builds[id])
		lines[id] = l.line()
	return lines


## A flight up, a landing along its top and a flight drawn down from the landing's far end.
static func _course() -> Dictionary:
	return {
		1: _stairs(Vector3(0, 0, 0), Vector3(0, 2, -4)),
		2: _stairs(Vector3(0, 2, -4), Vector3(0, 2, -10)),
		3: _stairs(Vector3(0, 2, -10), Vector3(0, 0, -14)),
	}


func _along_stairs_and_landings() -> void:
	var builds := _course()
	var track := CartTrack.through(_lines(builds), 1)
	check(track != null and Array(track.ids) == [1, 2, 3], "the track runs up the flight, along the landing and down the flight drawn from its top: %s" % [track.ids if track else null])
	check(not track.closed, "a track with two free ends is open")
	var start := track.at(0.0)
	var finish := track.at(track.length)
	check(start.y < 0.01 and finish.y < 0.01 and start.z > 0.0 and finish.z < -14.0, "it starts and ends on the ground a tread past each flight's foot: %s, %s" % [start, finish])
	var flight := StairLayout.new()
	flight.build(builds[1])
	var landing := StairLayout.new()
	landing.build(builds[2])
	var down := StairLayout.new()
	down.build(builds[3])
	var over := 0
	var clear := true
	var level := true
	for i in 400:
		var p := track.at(track.length * i / 399.0)
		for l: StairLayout in [flight, landing, down]:
			var tread := l.surface(p + Vector3.UP * 0.01)
			if is_nan(tread):
				continue
			over += 1
			clear = clear and p.y >= tread - 0.001
			if l == landing:
				level = level and is_equal_approx(p.y, 2.0)
	check(over > 300 and clear, "everywhere along the stairs the wheels run on or over the treads, never through them (%d points over treads)" % over)
	check(level, "along the landing the track runs level on its deck")
	var depth := 4.0 / flight.treads.size()
	for t: Vector3 in flight.treads:
		var front := t.z + depth * 0.5
		check(absf(_height_over(track, front) - t.y) < 0.02, "the track meets the front edge of every tread, at z %.2f: %.3f against %.3f" % [front, _height_over(track, front), t.y])
	var top := _height_over(track, -3.9)
	check(is_equal_approx(top, 2.0), "and runs level over the last tread onto the landing: %.3f" % top)
	var steps := 0
	var last := track.at(0.0)
	for i in range(1, 400):
		var p := track.at(track.length * i / 399.0)
		var dir := (p - last)
		if dir.length() > 0.001:
			steps += 1
			check(dir.z <= 0.0001, "the track never runs back where lines meet: %s to %s" % [last, p])
		last = p
	check(steps > 300, "it runs on")
	var t := CartTrack.through(_lines(builds), 2)
	check(Array(t.ids) == [1, 2, 3] or Array(t.ids) == [3, 2, 1], "from the landing it is the same track: %s" % [t.ids])
	check(is_equal_approx(t.length, track.length), "of the same length")
	check(track.at(track.distance_of(2, 0.5)).is_equal_approx(Vector3(0, 2, -7)), "half way along the landing is its middle")
	var where := track.locate(track.distance_of(3, 0.25))
	check(where[0] == 3 and is_equal_approx(where[1], 0.25), "a place on the track names the stairs it is on and how far along: %s" % [where])


static func _height_over(track: CartTrack, z: float) -> float:
	var lo := 0.0
	var hi := track.length
	for i in 40:
		var mid := (lo + hi) * 0.5
		if track.at(mid).z > z:
			lo = mid
		else:
			hi = mid
	return track.at(lo).y


func _joins() -> void:
	var builds := _course()
	builds[4] = _stairs(Vector3(0, 0, -14), Vector3(0, 3, -14.5))
	check(StairLayout.classify(builds[4]) == StairLayout.Kind.LADDER, "a ladder at the end")
	var track := CartTrack.through(_lines(builds), 1)
	check(not track.ids.has(4), "no track runs up a ladder")
	check(CartTrack.through(_lines(builds), 4) == null, "nor is there one on it")
	builds[5] = _stairs(Vector3(5, 0, 5), Vector3(5, 0, 0))
	check(not CartTrack.through(_lines(builds), 1).ids.has(5), "stairs whose ends lie apart are separate tracks")
	builds[6] = _stairs(Vector3(0.3, 0, 0.4 + CartTrack.JOIN * 0.9), Vector3(0.3, 0, 6))
	check(CartTrack.through(_lines(builds), 1).ids.has(6), "stairs whose ends lie within %.1f m join" % CartTrack.JOIN)
	var side := {1: _stairs(Vector3(0, 0, 0), Vector3(0, 0, -6)), 2: _stairs(Vector3(0.8, 0, -0.2), Vector3(0.8, 0, -6))}
	check(Array(CartTrack.through(_lines(side), 1).ids) == [1], "two landings side by side make no hairpin")
	var bridge := _stairs(Vector3(0, 2, -10), Vector3(10, 2, -10), 1.2, 0.5)
	var single := _stairs(Vector3(0, 2, -10), Vector3(10, 2, -10), StairLayout.WIDTH.x, 0.5)
	check(StairLayout.decked(bridge) and not StairLayout.decked(single), "a plank bridge is ridden, a single rope is not")
	var hung := StairLayout.new()
	hung.build(bridge)
	var deck := hung.line()
	check(deck.size() > 10 and deck[deck.size() / 2].y < 1.6, "a bridge's track follows its deck's hang: %s" % (deck[deck.size() / 2] if deck.size() > 0 else Vector3.ZERO))


func _loop() -> void:
	var builds := {
		1: _stairs(Vector3(0, 0, 0), Vector3(10, 0, 0)),
		2: _stairs(Vector3(10, 0, 0), Vector3(10, 0, 10)),
		3: _stairs(Vector3(0, 0, 10), Vector3(10, 0, 10)),
		4: _stairs(Vector3(0, 0, 0), Vector3(0, 0, 10)),
	}
	var track := CartTrack.through(_lines(builds), 2)
	check(track.closed and track.ids.size() == 4, "four landings round a square close into a loop: %s" % [track.ids])
	check(is_equal_approx(track.length, 40.0), "forty metres round")
	check(track.at(3.0).is_equal_approx(track.at(43.0)) and track.at(-3.0).is_equal_approx(track.at(37.0)), "a train runs round and round it")
	var lead := 39.5
	var pace := 2.0
	for i in 60:
		var moved := track.ride(lead, pace, 0.0, 3, 1.0 / 60.0)
		lead = moved.x
		pace = moved.y
	check(lead < 2.0 and pace == 2.0, "with no end to brake for it keeps its pace past where it started: %.2f at %.2f" % [lead, pace])


func _train() -> void:
	var track := CartTrack.through(_lines(_course()), 1)
	var middle := track.distance_of(1, 0.6)
	var cars := track.train(middle, 3)
	check(cars.size() == 3, "a train of three")
	check(cars[1].origin.is_equal_approx(track.at(middle)), "its middle cart stands at its middle")
	for i in range(1, 3):
		check(absf(track.at(middle + (1 - i) * CartTrack.PITCH).distance_to(cars[i].origin)) < 0.001, "each cart stands a pitch behind the one before it")
	var back := CartTrack.through(_lines(_course()), 3)
	var flipped := _course()
	flipped[13] = flipped[1]
	flipped[11] = flipped[3]
	flipped.erase(1)
	flipped.erase(3)
	var other := CartTrack.through(_lines(flipped), 2)
	var same := other.train(other.distance_of(13, 0.6), 3)
	check(Array(back.ids) == [1, 2, 3] and Array(other.ids) == [11, 2, 13], "a track runs one way whichever stairs it is found from, and renumbered, the other way: %s" % [other.ids])
	var stays := true
	for c in cars:
		stays = stays and same.any(func(x: Transform3D) -> bool: return x.origin.distance_to(c.origin) < 0.001)
	check(stays, "and a train stands alike either way")
	for c in cars:
		var ahead := -c.basis.z
		check(ahead.y > 0.2 and ahead.z < 0.0, "each faces up the flight, pitched with it: %s" % ahead)
		check(c.basis.x.y == 0.0 or absf(c.basis.x.y) < 0.001, "and stands level across it")
	var range := track.middle_range(3)
	check(is_equal_approx(range.x, CartTrack.PITCH) and is_equal_approx(range.y, track.length - CartTrack.PITCH), "the whole train stays on an open track: %s" % range)


func _pace() -> void:
	var track := CartTrack.through(_lines(_course()), 1)
	var lead := track.middle_range(2).x
	var pace := 0.0
	var step := 1.0 / 60.0
	var moved := track.ride(lead, pace, 0.2, 2, step)
	check(moved.y == 0.0, "a stick inside its dead zone sets no pace")
	for i in 60:
		moved = track.ride(lead, pace, 1.0, 2, step)
		lead = moved.x
		pace = moved.y
	check(is_equal_approx(pace, CartTrack.THROTTLE), "a second of full stick gains a throttle's pace: %.3f" % pace)
	var held := pace
	for i in 30:
		moved = track.ride(lead, pace, 0.0, 2, step)
		lead = moved.x
		pace = moved.y
	check(pace == held, "let go, the stick leaves the pace where it set it")
	for i in 600:
		moved = track.ride(lead, pace, 1.0, 2, step)
		lead = moved.x
		pace = moved.y
		check(pace <= CartTrack.FASTEST, "never faster than the fastest")
	check(is_equal_approx(lead, track.middle_range(2).y) and pace == 0.0, "the train brakes to rest at the track's end: %.2f of %.2f at %.2f" % [lead, track.length, pace])
	for i in 30:
		moved = track.ride(lead, pace, -1.0, 2, step)
		lead = moved.x
		pace = moved.y
	check(pace < 0.0 and lead < track.length, "pulled back, it runs the other way")
	for i in 600:
		moved = track.ride(lead, pace, 0.6, 2, step)
		lead = moved.x
		pace = moved.y
		if pace > 0.0:
			break
	for i in 30:
		moved = track.ride(lead, pace, 0.0, 2, step)
		pace = moved.y
	check(pace == 0.0 or pace >= CartTrack.CREEP, "pushed back through a stop and let go slow, it eases to a stop")


func _commands() -> void:
	var d := _stairs(Vector3.ZERO, Vector3(0, 2, -4))
	d.carts = 3
	d.train_at = 0.4
	check(Commands._stairs(d) != null, "stairs may hold a train")
	for bad: Array in [["carts", CartTrack.MOST + 1], ["carts", -1], ["carts", 2.0], ["train_at", 1.5], ["train_at", NAN], ["train_at", 0]]:
		var wrong := d.duplicate()
		wrong[bad[0]] = bad[1]
		check(Commands._stairs(wrong) == null, "a %s of %s is refused" % bad)
	var ladder := d.duplicate()
	ladder.b = Vector3(0, 3, -0.5)
	check(Commands._stairs(ladder) == null, "a ladder holds no carts")
	ladder.carts = 0
	check(Commands._stairs(ladder) != null, "but stands without them")
	var charged: float = Budget.stairs(d).wall_m2 - Budget.stairs(d.merged({"carts": 0}, true)).wall_m2
	check(is_equal_approx(charged, 3.0 * Budget.CART_M2), "each cart is charged against the build budget")


## The boards of a cart's tub close every corner and seam with their rounding (Carts.ROUND) taken off, the floor
## spans the whole inside, and no two of their faces share a plane.
func _tub() -> void:
	var boards := Carts._cart(Color.WHITE, 1).filter(func(b: Dictionary) -> bool: return b.kind == "plank")
	var boxes := boards.map(func(b: Dictionary) -> AABB:
		var size: Vector3 = b.xform.basis.get_scale()
		return AABB(b.xform.origin - size * 0.5, size))
	var solid := func(p: Vector3) -> bool:
		return boxes.any(func(box: AABB) -> bool: return AABB(box.position + box.size * Carts.ROUND, box.size * (1.0 - Carts.ROUND * 2.0)).has_point(p))
	var inner := Vector2(Carts.TUB.x * 0.5 - Carts.THICK, Carts.TUB.z * 0.5 - Carts.LIP - Carts.THICK)
	var open := []
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			for k in 21:
				var y := lerpf(Carts.TUB.y + 0.005, Carts.TUB.y + Carts.WALLS - Carts.LIP - 0.02, k / 20.0)
				var corner := Vector3(sx * (inner.x + 0.01), y, sz * (inner.y + 0.01))
				var side := Vector3(sx * (inner.x + 0.01), Carts.TUB.y + 0.005, sz * (inner.y - 0.01) * k / 20.0)
				var end := Vector3(sx * (inner.x - 0.01) * k / 20.0, Carts.TUB.y + 0.005, sz * (inner.y + 0.01))
				for p: Vector3 in [corner, side, end]:
					if not solid.call(p):
						open.append(p)
	for i in 21:
		for j in 21:
			var p := Vector3((inner.x - 0.015) * (i / 10.0 - 1.0), Carts.TUB.y - Carts.FLOOR * 0.5, (inner.y - 0.015) * (j / 10.0 - 1.0))
			if not solid.call(p):
				open.append(p)
	check(open.is_empty(), "a cart's tub has no opening at its corners, along its floor's edges or in its floor: %s" % [open.slice(0, 4)])
	var shared := []
	for i in boxes.size():
		for j in range(i + 1, boxes.size()):
			var a: AABB = boxes[i]
			var b: AABB = boxes[j]
			if not a.grow(0.001).intersects(b):
				continue
			for axis in 3:
				for fa: float in [a.position[axis], a.end[axis]]:
					for fb: float in [b.position[axis], b.end[axis]]:
						if absf(fa - fb) < 0.002:
							shared.append([i, j, axis])
	check(shared.is_empty(), "no two of a tub's boards share a face's plane: %s" % [shared])


func _set_and_ride() -> void:
	var world: World = main.world
	var rig: Rig = main.rig
	var hand: Hand = rig.right
	var carts: Carts = world.stairs.carts
	world.submit({"op": "wipe"})
	world.settle()
	var g := world.terrain.ground(20, 20)
	for d: Dictionary in _course().values():
		world.submit(d.merged({"op": "stairs", "a": d.a + g, "b": d.b + g}, true))
	world.submit({"op": "stairs"}.merged(_stairs(g + Vector3(4, 0, 0), g + Vector3(4, 3, -0.5))))
	world.stairs._process(10.0)
	var ids: Array = world.state.stairs.keys()
	ids.sort()
	hand.tool = Hand.Tool.STAIRS
	var tool: StairTool = main.stair_tool
	var aim := func(at: Vector3) -> Dictionary: return tool.aim(at + Vector3.UP * 5.0, Vector3.DOWN)
	var hit: Dictionary = aim.call(g + Vector3(0, 1, -2))
	check(hit.get("stair") == ids[0], "the stairs tool points at the flight")
	tool.begin(hand, hit.point, StairTool.WIDTH, hit.stair)
	tool.end(hand)
	var first: Dictionary = world.state.stairs[ids[0]]
	check(first.carts == 1 and absf(first.train_at - 0.5) < 0.12, "a tap of the stairs tool on the flight sets a cart where it pointed: %d at %.2f" % [first.carts, first.train_at])
	check(world.state.stairs.size() == 4, "and draws no stairs")
	carts.lay_now()
	check(carts.trains.size() == 1 and carts.trains[ids[0]].carts.size() == 1, "the cart stands on the flight")
	var cart: Node3D = carts.trains[ids[0]].carts[0]
	check(absf(cart.global_position.y - (g.y + 1.0)) < 0.3, "half way up it: %s" % cart.global_position)
	var landing: Dictionary = aim.call(g + Vector3(0, 2, -8))
	tool.begin(hand, landing.point, StairTool.WIDTH, landing.stair)
	tool.end(hand)
	tool.begin(hand, landing.point, StairTool.WIDTH, landing.stair)
	tool.end(hand)
	check(world.state.stairs[ids[0]].carts == 3 and world.state.stairs[ids[1]].carts == 0, "taps on the landing couple carts onto the train on its track")
	var ladder: Dictionary = aim.call(g + Vector3(4.2, 2, -0.3))
	if ladder.has("stair"):
		tool.begin(hand, ladder.point, StairTool.WIDTH, ladder.stair)
		tool.end(hand)
	check(world.state.stairs[ids[3]].carts == 0, "a tap on a ladder sets none")
	world.undo()
	carts.lay_now()
	check(world.state.stairs[ids[0]].carts == 2 and carts.trains[ids[0]].carts.size() == 2, "undo takes the last cart off")
	world.redo()
	carts.lay_now()
	var train: Carts.Train = carts.trains[ids[0]]
	check(train.carts.size() == 3, "redo couples it again")
	var snap := world.snapshot()
	world.submit({"op": "wipe"})
	world.settle()
	world.restore(snap)
	world.stairs._process(10.0)
	carts.lay_now()
	check(carts.trains.size() == 1 and carts.trains.values()[0].carts.size() == 3, "a garden rebuilt from its snapshot keeps the train")
	train = carts.trains.values()[0]
	var lead := train.carts[0].global_position
	rig.teleport(lead, 0.0)
	await until(func() -> bool: return carts.riding != null, "a teleport into a cart boards it")
	var head := rig.head.global_position
	check(Vector2(head.x - lead.x, head.z - lead.z).length() < 0.01, "the player stands in the middle of the cart")
	check(absf(rig.global_position.y - lead.y - Carts.TUB.y) < 0.01, "on its floor")
	Hand.injected_sticks["right_hand"] = Vector2(0, 1)
	hand.expressions = AvatarMenu.new({}, null, [])
	hand.expressions.opened = [{"type": "radial"}]
	hand.set_process(false)
	await frames(30)
	check(train.pace == 0.0, "while an expression turns, the stick leaves the train standing: %.2f m/s" % train.pace)
	hand.expressions = null
	hand.set_process(true)
	var from := rig.global_position
	await frames(90)
	Hand.injected_sticks.erase("right_hand")
	var ahead := rig.global_position
	check(train.pace > 1.0 and ahead.z < from.z - 0.5, "the right stick pushed forward rides the train on: %.2f m/s, %s to %s" % [train.pace, from, ahead])
	check(absf(rig.global_position.y - train.carts[0].global_position.y - Carts.TUB.y) < 0.01, "the player rides in the cart")
	await frames(600)
	check(train.pace == 0.0 and train.middle > train.track.middle_range(3).y - 0.05, "left alone it rides to the track's end and stops there")
	check(rig.global_position.z < g.z - 14.0, "carrying the player off the far flight: %s" % rig.global_position)
	rig.snap_turn(Rig.SNAP, rig.left)
	await frames(2)
	var turned := rig.head.global_position
	var lead_cart: Vector3 = train.carts[0].global_position
	check(carts.riding == train and Vector2(turned.x - lead_cart.x, turned.z - lead_cart.z).length() < 0.05, "a snap turn leaves the rider in the cart: %s over %s" % [turned, lead_cart])
	rig.snap_turn(-Rig.SNAP, rig.left)
	Hand.injected_sticks["right_hand"] = Vector2(0, -1)
	await frames(60)
	Hand.injected_sticks.erase("right_hand")
	check(train.pace < 0.0, "pulled back it runs back")
	Hand.injected_sticks["right_hand"] = Vector2(0, 1)
	await until(func() -> bool: return train.pace >= 0.0, "pushed forward it slows")
	Hand.injected_sticks.erase("right_hand")
	await frames(30)
	check(train.pace == 0.0, "and stops")
	var stopped := train.track.locate(train.middle)
	var places: Array = train.carts.map(func(c: Node3D) -> Vector3: return c.global_position)
	var off := world.terrain.ground(26, 20)
	rig.teleport(off, 0.0)
	await until(func() -> bool: return carts.riding == null, "a teleport off the train leaves it")
	carts.lay_now()
	var held: Dictionary = world.state.stairs
	check(stopped[0] == ids[2] and held[ids[2]].carts == 3 and held[ids[0]].carts == 0 and absf(held[ids[2]].train_at - stopped[1]) < 0.001, "getting off sets the train where it stopped, on the stairs under its first cart: %s" % [stopped])
	var stood: Vector3 = carts.trains[ids[2]].carts[0].global_position
	check(places.any(func(p: Vector3) -> bool: return p.distance_to(stood) < 0.01), "it stands where the ride left it")
	world.undo()
	carts.lay_now()
	check(held[ids[0]].carts == 3 and held[ids[2]].carts == 0 and carts.trains.has(ids[0]), "undo sets it back where it was")
	world.redo()
	carts.lay_now()
	check(carts.trains.has(ids[2]), "and redo where the ride left it")
	world.undo()
	carts.lay_now()
	world.submit({"op": "take", "of": "stairs", "ids": PackedInt32Array([ids[1]])})
	carts.lay_now()
	check(carts.trains.has(ids[0]) and Array(carts.trains[ids[0]].track.ids) == [ids[0]], "taking the landing breaks the track at the flight")
	world.submit({"op": "take", "of": "stairs", "ids": PackedInt32Array([ids[0]])})
	carts.lay_now()
	check(carts.trains.is_empty() and carts.get_child_count() == 0 or carts.get_children().all(func(c: Node) -> bool: return c.is_queued_for_deletion()), "taking the flight takes its train and rails")
	hand.tool = Hand.Tool.WALLS
	world.submit({"op": "wipe"})
	world.settle()


## Two trains whose stairs a landing later joins ride as one, which getting off sets on the stairs it stopped on.
func _joined_trains() -> void:
	var world: World = main.world
	var carts: Carts = world.stairs.carts
	var rig: Rig = main.rig
	world.submit({"op": "wipe"})
	world.settle()
	var g := world.terrain.ground(-20, 20)
	g.y += 0.5
	var west := _stairs(g, g + Vector3(-6, 0, 0)).merged({"carts": 4, "train_at": 0.5}, true)
	var east := _stairs(g + Vector3(4, 0, 0), g + Vector3(10, 0, 0)).merged({"carts": 4, "train_at": 0.5}, true)
	for d: Dictionary in [west, east]:
		world.submit(d.merged({"op": "stairs"}))
	world.stairs._process(10.0)
	carts.lay_now()
	var ids: Array = world.state.stairs.keys()
	ids.sort()
	check(carts.trains.size() == 2, "two tracks, two trains")
	world.submit({"op": "stairs"}.merged(_stairs(g, g + Vector3(4, 0, 0))))
	world.stairs._process(10.0)
	carts.lay_now()
	ids = world.state.stairs.keys()
	ids.sort()
	check(carts.trains.size() == 1 and carts.trains.has(ids[0]) and carts.trains[ids[0]].carts.size() == CartTrack.MOST, "a landing joining their tracks makes one train of both, as long as a train may be, held by the first: %s" % [carts.trains.keys()])
	var train: Carts.Train = carts.trains[ids[0]]
	rig.teleport(train.carts[0].global_position, 0.0)
	await until(func() -> bool: return carts.riding == train, "a teleport boards the joined train")
	train.middle = train.track.distance_of(ids[1], 0.4)
	await frames(2)
	rig.teleport(world.terrain.ground(-20, 30), 0.0)
	await until(func() -> bool: return carts.riding == null, "and off it")
	carts.lay_now()
	var held: Dictionary = world.state.stairs
	check(held[ids[1]].carts == CartTrack.MOST and held[ids[0]].carts == 0 and absf(held[ids[1]].train_at - 0.4) < 0.01, "getting off sets the whole train on the stairs it stopped on: %s" % [[held[ids[0]].carts, held[ids[1]].carts, held[ids[2]].carts]])
	check(held[ids[2]].carts == 0 and carts.trains.size() == 1 and carts.trains.values()[0].carts.size() == CartTrack.MOST, "and no other stairs on the track holds carts")
	world.submit({"op": "wipe"})
	world.settle()


## Stairs laid past one end of a track can turn it to run the other way; the rider rides on in their cart, the same way.
func _flipped_mid_ride() -> void:
	var world: World = main.world
	var carts: Carts = world.stairs.carts
	var rig: Rig = main.rig
	world.submit({"op": "wipe"})
	world.settle()
	var g := world.terrain.ground(-20, -20) + Vector3.UP * 0.5
	world.submit({"op": "stairs"}.merged(_stairs(g + Vector3(-6, 0, 0), g).merged({"carts": 3, "train_at": 0.5}, true)))
	world.submit({"op": "stairs"}.merged(_stairs(g + Vector3(-12, 0, 0), g + Vector3(-6, 0, 0))))
	world.submit({"op": "stairs"}.merged(_stairs(g, g + Vector3(6, 0, 0))))
	world.stairs._process(10.0)
	carts.lay_now()
	var train: Carts.Train = carts.trains.values()[0]
	var first := train.track.ids[0]
	rig.teleport(train.carts[0].global_position, 0.0)
	await until(func() -> bool: return carts.riding == train, "a teleport boards the train")
	train.pace = 1.0
	await frames(20)
	var cart: Vector3 = train.carts[carts._seat_cart].global_position
	var going := signf(train.track.ahead(train.middle).x * train.pace)
	var was := rig.global_position
	world.submit({"op": "stairs"}.merged(_stairs(g + Vector3(-18, 0, 0), g + Vector3(-12, 0, 0))))
	world.stairs._process(10.0)
	await frames(1)
	var ridden := carts.riding
	check(ridden != null and ridden.track.ids[0] != first, "the new stairs turn the track: from %d to %d" % [first, ridden.track.ids[0] if ridden else -1])
	check(rig.global_position.distance_to(was) < 0.1, "the rider rides on from where they were: %s to %s" % [was, rig.global_position])
	var seat := ridden.carts[carts._seat_cart].global_position
	check(Vector2(seat.x - cart.x, seat.z - cart.z).length() < 0.1, "in the cart standing where theirs stood")
	var then := rig.global_position
	await frames(20)
	check(signf(rig.global_position.x - then.x) == going and absf(rig.global_position.x - then.x) > 0.2, "going the way they went: %s to %s" % [then, rig.global_position])
	rig.teleport(world.terrain.ground(-20, -30), 0.0)
	await until(func() -> bool: return carts.riding == null, "and off")
	world.submit({"op": "wipe"})
	world.settle()


func _demo() -> void:
	var steps := demo("res://../demo/carts.json")
	for s: Dictionary in steps:
		for leg: Array in s.get("pace", []):
			leg.resize(2)
	await play(steps)
	var carts: Carts = main.world.stairs.carts
	check(carts.trains.size() >= 1, "the demo sets a train")
	var biggest := 0
	var kinds := {}
	for t: Carts.Train in carts.trains.values():
		biggest = maxi(biggest, t.carts.size())
		for id in t.track.ids:
			kinds[main.world.stairs.layouts[id].kind] = true
	check(biggest >= 3, "a train of several carts")
	check(kinds.has(StairLayout.Kind.FLIGHT) and kinds.has(StairLayout.Kind.BRIDGE), "on a track up and down flights and across a bridge: %s" % [kinds.keys()])
	check(carts.riding != null and absf(carts.riding.middle - carts.riding.track.middle_range(carts.riding.carts.size()).y) < 0.05, "the demo rides to the end of the track")
	await play([{"op": "bare"}])


func _stress() -> void:
	var steps := Driver.read("res://../demo/stress.json")
	var at := steps.find_custom(func(s: Dictionary) -> bool: return s.get("name", "") == "carts/ride")
	check(at >= 0, "the stress scene has a carts/ride phase")
	if at < 0:
		return
	var wipe := step_before(steps, at, "bare")
	var bound := step_before(steps, wipe, "budget")
	var own := steps.slice(wipe, at).all(func(s: Dictionary) -> bool: return s.op != "label")
	check(own and steps[bound].bounded, "the phase is built on its own wipe within the build budget")
	if not own:
		return
	var ride := steps.find_custom(func(s: Dictionary) -> bool: return s.op == "ride", at)
	check(ride > at, "it rides in the phase")
	var phase := steps.slice(wipe, ride + 1).filter(func(s: Dictionary) -> bool: return s.op != "capture")
	for s: Dictionary in phase:
		for leg: Array in s.get("pace", []):
			leg.resize(2)
	var played := await play([steps[bound]] + phase)
	var carts: Carts = main.world.stairs.carts
	check(not played.failed, "the phase plays")
	check(main.world.fill() <= main.world.limit, "within the build budget: fill %.3f of %.3f" % [main.world.fill(), main.world.limit])
	check(main.world.stairs.layouts.size() == phase.filter(func(s: Dictionary) -> bool: return s.op == "stairs").size(), "every flight of the track stands")
	check(carts.trains.size() == 1 and carts.trains.values()[0].carts.size() == 6, "a train of six stands on the track")
	var houses: Array = main.tool.walls
	check(houses.size() >= 3, "a two-storey house and its wing stand where the budget leaves room: %d buildings" % houses.size())
	var t: Carts.Train = carts.trains.values()[0]
	var line := PackedVector2Array()
	for i in 200:
		var p := t.track.at(t.track.length * i / 199.0)
		line.append(Vector2(p.x, p.z))
	var last := 0.0
	for w: Wall in houses:
		var mid := Vector2.ZERO
		for q in w.layout.points:
			mid += Vector2(q.x, q.z) / w.layout.points.size()
		var apart := INF
		for p in line:
			apart = minf(apart, p.distance_to(mid))
		check(apart >= last - WING_OFF and (last > 0.0 or apart < 4.0), "the village grows from the street outward: a building %.1f m from the track after one %.1f m" % [apart, last])
		last = maxf(last, apart)
	check(carts.riding == t and t.middle > t.track.middle_range(t.carts.size()).y - 0.5, "the phase rides the train past the houses to the track's far end: %.1f of %.1f" % [t.middle, t.track.length])
	var eye := main.rig.head.global_position.y - carts.seat_cart().global_position.y - Carts.TUB.y
	check(absf(eye - Rig.EYE) < 0.05, "the rider's eye stands an eye height over the cart's floor: %.2f m" % eye)
	check(carts.seat_cart() == t.carts.reduce(func(a: Node3D, c: Node3D) -> Node3D: return c if c.global_position.y < a.global_position.y else a), "the rider rides the last cart, the lowest on the far flight")
	main.world.limit = INF
	await play([{"op": "bare"}])
