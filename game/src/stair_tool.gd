class_name StairTool
extends Node3D

## Metres, before a grip widens or narrows them.
const WIDTH := 1.2
## Metres past what else a ray meets that it still meets stairs.
const TIE := 0.05

var rig: Rig
var walls: WallTool
var world: World
var _strokes := {}

func _init(player: Rig, builder: WallTool, garden: World) -> void:
	rig = player
	walls = builder
	world = garden
	world.restored.connect(func():
		for hand in _strokes.keys():
			_cancel(hand))

func busy(hand: Hand = null) -> bool:
	return not _strokes.is_empty() if hand == null else _strokes.has(hand)

## `on`: the stairs the press began on, -1 if none, which a tap sets a cart on.
func begin(hand: Hand, at: Vector3, width := WIDTH, on := -1) -> void:
	_cancel(hand)
	var ghost := Stones.new()
	add_child(ghost)
	_strokes[hand] = {"data": {"a": at, "b": at, "width": clampf(width, StairLayout.WIDTH.x, StairLayout.WIDTH.y), "sag": 0.0, "rail": world.stairs.rail, "seed": randi(), "paint": walls.paint.duplicate(), "carts": 0, "train_at": 0.0}, "ghost": ghost, "on": on}

func extend(hand: Hand, at: Vector3) -> void:
	if not _strokes.has(hand):
		return
	var s: Dictionary = _strokes[hand]
	var d: Vector3 = at - s.data.a
	s.data.b = s.data.a + d.limit_length(Commands.STROKE_LENGTH)
	s.data.sag = walls.stair_sag(s.data)
	s.data.rail = world.stairs.rail
	var layout := StairLayout.new()
	layout.build(s.data)
	if layout.treads.size() != s.get("steps", 1):
		s.steps = layout.treads.size()
		Cues.play(Cues.Act.STAIRS_LAY, s.data.b, hand)
	s.ghost.lay(layout.stones)
	world.preview(hand, world.change_of(s.data.merged({"op": "stairs"})))

func end(hand: Hand) -> void:
	if not _strokes.has(hand):
		return
	var s: Dictionary = _strokes[hand]
	_strokes.erase(hand)
	if s.data.a.distance_to(s.data.b) < Commands.STAIRS_SHORTEST:
		s.ghost.queue_free()
		if s.on >= 0:
			set_cart(hand, s.on, s.data.a)
		return
	s.data.on = walls.stair_supports(s.data)
	var cmd: Dictionary = s.data.merged({"op": "stairs"})
	world.submit_cued(cmd, Cues.Act.STAIRS_SET, s.data.b, hand, func(): s.ghost.queue_free())

## A cart where `at` lies on stairs `id`, coupled to the train already on its track if there is one. Returns whether it
## asked for one: a ladder, a single rope, a full train or one its track is too short for takes none.
func set_cart(hand: Hand, id: int, at: Vector3) -> bool:
	var layouts: Dictionary = world.stairs.layouts
	if not layouts.has(id) or layouts[id].line().size() < 2:
		return false
	var holder := id
	var track: CartTrack
	var n := 0
	for t: Carts.Train in world.stairs.carts.trains.values():
		if t.track.ids.has(id):
			holder = t.holder
			track = t.track
			n = t.carts.size()
			break
	var d: Dictionary = world.state.stairs.get(holder, {})
	if d.is_empty():
		return false
	if track == null:
		track = CartTrack.through({id: layouts[id].line()}, id)
	if n >= CartTrack.MOST or (n + (1 if track.closed else 0)) * CartTrack.PITCH > track.length:
		return false
	var data := {"carts": d.carts + 1}
	if d.carts == 0:
		data.train_at = _fraction(layouts[id].line(), at)
	world.submit_cued({"op": "reshape", "of": "stairs", "id": holder, "data": data}, Cues.Act.STAIRS_SET, at, hand)
	return true


## How far along `line` the point of it nearest `p` lies, its first point 0 and its last 1.
static func _fraction(line: PackedVector3Array, p: Vector3) -> float:
	var total := 0.0
	var best := INF
	var found := 0.0
	for i in range(1, line.size()):
		var near := Geometry3D.get_closest_point_to_segment(p, line[i - 1], line[i])
		if near.distance_to(p) < best:
			best = near.distance_to(p)
			found = total + line[i - 1].distance_to(near)
		total += line[i - 1].distance_to(line[i])
	return clampf(found / total, 0.0, 1.0) if total > 0.0 else 0.0


func _cancel(hand: Hand) -> void:
	if _strokes.has(hand):
		_strokes[hand].ghost.queue_free()
		_strokes.erase(hand)

func _process(_delta: float) -> void:
	for hand in rig.hands:
		var buttons := hand.buttons
		if hand.tool != Hand.Tool.STAIRS or rig.aim_hand == hand:
			_cancel(hand)
		elif hand.tracked():
			var t := hand.global_transform
			var hit := aim(t.origin, -t.basis.z)
			hand.point(hit.get("point"), WallTool.TINT)
			if buttons.pressed("tool") and not hit.is_empty():
				begin(hand, hit.point, WIDTH, hit.get("stair", -1))
			if buttons.held("tool") and not hit.is_empty():
				extend(hand, hit.point)
			if buttons.released("tool"):
				end(hand)


## Stairs take a tie with what is under them, so a landing laid flush with the ground is still the one pointed at.
func aim(origin: Vector3, direction: Vector3) -> Dictionary:
	var hit := walls.aim(origin, direction)
	var stairs := world.stairs.pick(origin, direction, hit.get("along", INF) + TIE)
	return stairs if not stairs.is_empty() else hit
