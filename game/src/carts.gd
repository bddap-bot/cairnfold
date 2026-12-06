class_name Carts
extends Node3D

## The trains on the garden's stairs, each with its middle where its stairs' `train_at` sets it, and the ride of the
## one the player stands in. Getting off sets the train where it stopped, one garden edit; until then the ride is the rider's own.

## Metres: a cart's tub across, its floor over the rails, and its length.
const TUB := Vector3(0.95, 0.32, 1.05)
const WALLS := 0.42
## Metres: a wall board's thickness, the floor's, and how far an end board stands inside the sides' ends, tops and feet.
const THICK := 0.05
const FLOOR := 0.06
const LIP := 0.01
## Of a board's size along each axis, how far its edges round off: a stone's rounding is too wide to close a corner.
const ROUND := 0.03
const GAUGE := 0.62
## Metres past a cart's sides a landing still stands in it.
const BOARD := 0.1
const PLANK := Color(0.5, 0.33, 0.17)
const IRON := Color(0.16, 0.15, 0.14)

static var _plank_mesh: ArrayMesh

class Train:
	## The stairs holding it in the garden: of those on its track holding carts, the first laid.
	var holder := -1
	var track: CartTrack
	## How far along its track its middle stands.
	var middle := 0.0
	var pace := 0.0
	var carts: Array[Node3D] = []
	var rails: Stones
	var wood := Color.WHITE

var stairs: Stairs
## Null until Main gives it one.
var rig: Rig
## By holder.
var trains := {}
## Null while the player rides none.
var riding: Train
var _seat_cart := 0
## Which way along the track the rider faces, so a stick pushed forward rides the train the way they look.
var _facing := 1.0
var _stale := false


func _init(on: Stairs) -> void:
	stairs = on


func lay_later() -> void:
	_stale = true


func _process(delta: float) -> void:
	var was := seat_cart().global_position if riding != null else Vector3.ZERO
	if _stale:
		lay_now()
	if riding == null:
		return
	var cart := seat_cart()
	var facing := (-rig.head.global_basis.z).dot(-cart.global_basis.z)
	if absf(facing) > 0.3:
		_facing = signf(facing)
	var expressing := rig.hands.any(func(h: Hand) -> bool: return h.expressions != null and not h.expressions.state.turning().is_empty())
	var moved := riding.track.ride(riding.middle, riding.pace, 0.0 if expressing else rig.right.stick().y * _facing, riding.carts.size(), delta)
	riding.middle = moved.x
	riding.pace = moved.y
	_pose(riding)
	rig.ride(cart.global_position - was, cart.global_position.y + TUB.y)


## The cart the rider stands in.
func seat_cart() -> Node3D:
	return riding.carts[_seat_cart]


## Lays every train again from the garden, one a track: carts held by several stairs on one track join the first's
## train, up to CartTrack.MOST. A train whose track and carts are as they were stays as it stands; the one ridden keeps
## its place on whichever train holds its track now, and with no track left the ride ends.
func lay_now() -> void:
	_stale = false
	var lines := {}
	for id: int in stairs.layouts:
		lines[id] = stairs.layouts[id].line()
	var held: Dictionary = stairs.world.state.stairs
	var ids := stairs.layouts.keys()
	ids.sort()
	var claimed := {}
	var groups: Array[Dictionary] = []
	for id: int in ids:
		var n: int = held.get(id, {}).get("carts", 0)
		if n == 0:
			continue
		if claimed.has(id):
			claimed[id].n = mini(claimed[id].n + n, CartTrack.MOST)
			continue
		var track := CartTrack.through(lines, id)
		if track == null:
			continue
		var group := {"holder": id, "track": track, "n": n}
		for k in track.ids:
			claimed[k] = group
		groups.append(group)
	var seat := {}
	if riding != null:
		var s := CartTrack.cart_at(riding.middle, _seat_cart, riding.carts.size())
		seat = {"on": riding.track.locate(s), "middle": riding.track.locate(riding.middle), "from_middle": s - riding.middle, "at": riding.carts[_seat_cart].global_position, "way": riding.track.ahead(s) * signf(riding.pace), "pace": absf(riding.pace)}
	riding = null
	var was := trains
	trains = {}
	for g: Dictionary in groups:
		var old: Train = was.get(g.holder)
		var wood := Palette.tint(Palette.Element.WOOD, held[g.holder].paint[Palette.Element.WOOD])
		var track: CartTrack = g.track
		var t := old
		if old != null and old.carts.size() == g.n and old.track.points == track.points and old.wood == wood:
			was.erase(g.holder)
		else:
			t = _train(g.holder, g.n, wood)
		t.track = track
		var ends := track.middle_range(g.n)
		t.middle = clampf(track.distance_of(g.holder, held[g.holder].train_at), ends.x, ends.y)
		t.pace = 0.0
		if riding == null and not seat.is_empty() and track.ids.has(seat.on[0]):
			_carry_on(t, seat)
		if t.rails == null:
			t.rails = Stones.new()
			t.rails.lay(rails_of(track))
			add_child(t.rails)
		_pose(t)
		trains[g.holder] = t
	for t: Train in was.values():
		for node: Node3D in t.carts + [t.rails]:
			node.queue_free()


## Rides on in train `t` from `seat`, the rider's cart and its train as they stood before it was laid again: the train
## where it stood, the rider in the cart now standing nearest theirs, at the pace they had the way they went, whichever
## way the track now runs.
func _carry_on(t: Train, seat: Dictionary) -> void:
	var n := t.carts.size()
	var track := t.track
	var ends := track.middle_range(n)
	var mid: float
	if track.ids.has(seat.middle[0]):
		mid = track.distance_of(seat.middle[0], seat.middle[1])
	else:
		var s := track.distance_of(seat.on[0], seat.on[1])
		mid = s - seat.from_middle if track.at(s - seat.from_middle).distance_to(seat.at) < track.at(s + seat.from_middle).distance_to(seat.at) else s + seat.from_middle
	t.middle = clampf(mid, ends.x, ends.y)
	var best := INF
	for i in n:
		var off := track.at(CartTrack.cart_at(t.middle, i, n)).distance_to(seat.at)
		if off < best:
			best = off
			_seat_cart = i
	var forward := track.ahead(CartTrack.cart_at(t.middle, _seat_cart, n)).dot(seat.way) >= 0.0
	t.pace = seat.pace if forward else -seat.pace
	riding = t


func _train(holder: int, n: int, wood: Color) -> Train:
	var t := Train.new()
	t.holder = holder
	t.wood = wood
	for i in n:
		var cart := Stones.new(plank_mesh())
		cart.lay(_cart(wood, holder * CartTrack.MOST + i))
		add_child(cart)
		t.carts.append(cart)
	return t


func _pose(t: Train) -> void:
	var at := t.track.train(t.middle, t.carts.size())
	for i in t.carts.size():
		t.carts[i].global_transform = at[i]


static func rails_of(track: CartTrack) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in range(1, track.points.size()):
		var a := track.points[i - 1]
		var b := track.points[i]
		var flat := Vector3(b.x - a.x, 0, b.z - a.z)
		if flat.length() < 0.01:
			continue
		var side := flat.normalized().cross(Vector3.UP)
		var along := (b - a).normalized()
		for sign_x: float in [-1.0, 1.0]:
			var at := (a + b) * 0.5 + Vector3.UP * 0.03 + side * sign_x * GAUGE * 0.5
			out.append(_box(at, Basis(side, along.cross(side), along), Vector3(0.06, 0.06, a.distance_to(b) + 0.06), IRON, "rail"))
	return out


## Flat-faced, so a board's shadows and outline stay straight.
static func plank_mesh() -> ArrayMesh:
	if _plank_mesh == null:
		_plank_mesh = Meshes.rounded_box(ROUND, 3, 61, 0.0)
	return _plank_mesh


## A tub of planks on four iron wheels, every part laid in `plank_mesh`, its rails' line at its origin and its length
## along -z. The sides run the tub's length; the ends stand a lip inside the sides' ends, tops and feet, reaching halfway
## into the sides, and the floor's edges reach into the boards around it, so no seam opens at a corner and no two faces
## lie in one plane.
static func _cart(wood: Color, seed: int) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var out: Array[Dictionary] = []
	var tint := func() -> Color: return PLANK * wood * rng.randf_range(0.9, 1.05)
	out.append(_box(Vector3(0, TUB.y - FLOOR * 0.5, 0), Basis(), Vector3(TUB.x - THICK * 1.5, FLOOR, TUB.z - LIP * 2.0 - THICK), tint.call(), "plank"))
	var foot := TUB.y - FLOOR / 3.0
	var top := TUB.y + WALLS
	for sign_x: float in [-1.0, 1.0]:
		out.append(_box(Vector3(sign_x * (TUB.x - THICK) * 0.5, (foot + top) * 0.5, 0), Basis(), Vector3(THICK, top - foot, TUB.z), tint.call(), "plank"))
		out.append(_box(Vector3(0, (foot + top) * 0.5, sign_x * (TUB.z * 0.5 - LIP - THICK * 0.5)), Basis(), Vector3(TUB.x - THICK, top - foot - LIP * 2.0, THICK), tint.call(), "plank"))
		for sign_z: float in [-1.0, 1.0]:
			out.append(_box(Vector3(sign_x * GAUGE * 0.5, 0.16, sign_z * TUB.z * 0.3), Basis(), Vector3(0.05, 0.2, 0.2), IRON, "rail"))
	out.append(_box(Vector3(0, TUB.y - 0.1, 0), Basis(), Vector3(GAUGE, 0.08, TUB.z * 0.8), tint.call(), "beam"))
	return out


static func _box(at: Vector3, basis: Basis, size: Vector3, color: Color, kind: String) -> Dictionary:
	return {"xform": Transform3D(basis.scaled_local(size), at), "color": color, "ao": 0.9, "variant": 0, "kind": kind}


## The train and cart whose tub `feet` stand in, give or take BOARD, as [train, index], or [].
func standing_in(feet: Vector3) -> Array:
	for t: Train in trains.values():
		for i in t.carts.size():
			var local := t.carts[i].global_transform.affine_inverse() * feet
			if absf(local.x) <= TUB.x * 0.5 + BOARD and absf(local.z) <= TUB.z * 0.5 + BOARD and local.y > -0.8 and local.y < 1.2:
				return [t, i]
	return []


## Once a teleport lands: in a cart, the player stands in the middle of its floor and rides; anywhere else they get off.
func landed() -> void:
	var head := rig.head.global_position
	var found := standing_in(Vector3(head.x, rig.global_position.y, head.z))
	if found.is_empty() or found[0] != riding:
		_alight()
	if found.is_empty():
		return
	riding = found[0]
	_seat_cart = found[1]
	var cart := seat_cart().global_position
	rig.ride(Vector3(cart.x - head.x, cart.y + TUB.y - rig.global_position.y, cart.z - head.z), cart.y + TUB.y)


## Sets the train the player leaves where it stopped: the stairs under its middle hold all of it there, and any other
## stairs on its track holding carts give theirs up to it, one edit.
func _alight() -> void:
	if riding == null:
		return
	var t := riding
	riding = null
	t.pace = 0.0
	var held: Dictionary = stairs.world.state.stairs
	var where := t.track.locate(t.middle)
	var on: int = where[0]
	if not held.has(on):
		return
	var cmds := []
	var data := {}
	if held[on].carts != t.carts.size():
		data.carts = t.carts.size()
	if data.has("carts") or absf(held[on].train_at - where[1]) >= 0.001:
		data.train_at = where[1]
	if not data.is_empty():
		cmds.append({"op": "reshape", "of": "stairs", "id": on, "data": data})
	for id in t.track.ids:
		if id != on and held.has(id) and held[id].carts > 0:
			cmds.append({"op": "reshape", "of": "stairs", "id": id, "data": {"carts": 0}})
	if not cmds.is_empty():
		stairs.world.submit(cmds[0] if cmds.size() == 1 else {"op": "batch", "cmds": cmds})
