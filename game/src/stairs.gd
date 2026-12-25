class_name Stairs
extends Node3D

var masonry: Masonry
var layouts := {}
## The style last turned to on this machine.
var rail := "stone"
var _growing := {}
## Taken layouts, freed FREES a frame: a wiped garden's 78 at once took a Steam Deck 2 ms.
const FREES := 20
var _to_free: Array[StairLayout] = []
var world: World
var carts := Carts.new(self)

func _init(shared: Masonry, garden: World) -> void:
	masonry = shared
	world = garden
	add_child(carts)

func put(id: int, data: Dictionary) -> void:
	var layout := StairLayout.new()
	layout.build(data)
	layouts[id] = layout
	var shown := Stones.new()
	shown.lay(layout.stones)
	shown.reveal(0)
	add_child(shown)
	_growing[id] = {"node": shown, "count": 0.0, "shown": -1}
	carts.lay_later()

func take(id: int) -> void:
	_to_free.append(layouts[id])
	layouts.erase(id)
	_stop_growing(id)
	masonry.remove(Masonry.build_owner(id))
	carts.lay_later()

func _process(delta: float) -> void:
	_to_free = _to_free.slice(FREES)
	for id: int in _growing.keys():
		var growth: Dictionary = _growing[id]
		var layout: StairLayout = layouts[id]
		growth.count += delta * 80.0
		var n := mini(int(growth.count), layout.stones.size())
		if n == growth.shown:
			continue
		growth.shown = n
		growth.node.reveal(n)
		if n == layout.stones.size():
			_place(id)

func show_reshaped(id: int, data := {}) -> void:
	var layout := StairLayout.new()
	layout.build(World.reshaped(world.state.stairs[id], data))
	layouts[id] = layout
	_place(id)
	carts.lay_later()

func _place(id: int) -> void:
	masonry.place(Masonry.build_owner(id), Wall.stone_parts(layouts[id].stones, Wall.kinds()))
	_stop_growing(id)


func _stop_growing(id: int) -> void:
	if _growing.has(id):
		_growing[id].node.queue_free()
		_growing.erase(id)


func laying() -> bool:
	return not _growing.is_empty()

## {stair, point, along, kind, side}, `side` whether a side of the stone was struck; empty if none.
func pick(origin: Vector3, direction: Vector3, reach: float) -> Dictionary:
	var best := {}
	for id: int in layouts:
		var layout: StairLayout = layouts[id]
		var near: Variant = layout.bounds.intersects_ray(origin, direction)
		if near == null and not layout.bounds.has_point(origin) or near != null and origin.distance_to(near) >= reach:
			continue
		for piece: Dictionary in layout.solids:
			var x: Transform3D = piece.xform
			var inverse := x.affine_inverse()
			var box := AABB(-Vector3.ONE * 0.5, Vector3.ONE)
			var hit: Variant = box.intersects_ray(inverse * origin, inverse.basis * direction)
			if hit != null:
				var point: Vector3 = x * hit
				var distance := origin.distance_to(point)
				if distance < reach:
					reach = distance
					var side := Rig.side(inverse.basis.transposed() * Rig.box_normal(box, hit))
					best = {"stair": id, "point": point, "along": distance, "kind": piece.kind, "side": side}
	return best


## -INF if none.
func floor_under(p: Vector3) -> float:
	var y := -INF
	for layout: StairLayout in layouts.values():
		var t := layout.surface(p)
		if t <= p.y + StairLayout.RISE:
			y = maxf(y, t)
	return y
