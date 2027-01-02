class_name IvyLayout
extends RefCounted

## Each leaf here is drawn as a card cut into a spray of leaves (Meshes.sprig).

const STEP := 0.1
const RATE := 0.15
const END := 0.6
const MARGIN := 0.1
const MAX_CLIMB := 3.6
const MAX_BRANCHES := 8
const FACE := WallLayout.THICKNESS * 0.51
## A leaf hangs, turned at most this far from straight down, its tip lifted off the leaves under it, both in radians.
const HANG := 1.1
const LIFT := Vector2(0.12, 0.4)
## Metres a leaf stands aside of its stem.
const SPREAD := 0.07
const GREENS := [Color(0.13, 0.27, 0.07), Color(0.17, 0.33, 0.08), Color(0.11, 0.24, 0.09)]
const YOUNG := Color(0.36, 0.52, 0.14)


## In growth order; `t` is seconds after the wall was finished.
static func grow(wall: WallLayout) -> Array[Dictionary]:
	var leaves: Array[Dictionary] = []
	var total := wall.length()
	if total < END * 2.0 + 0.4:
		return leaves
	var roots := RandomNumberGenerator.new()
	roots.seed = wall.seed * 7919 + 13
	var k := 0
	var inner := wall.inner_side()
	for side in [-1.0, 1.0]:
		var s := END + roots.randf_range(0.0, 1.4)
		while s < total - END:
			# Each vine draws from its own stream, so raising a wall or cutting an arch leaves the other vines where they were.
			var rng := RandomNumberGenerator.new()
			rng.seed = hash([wall.seed, k])
			k += 1
			if roots.randf() < 0.85 and side != inner and not blocked(wall, s, _root(wall, s) + 0.03):
				_vine(wall, Vector2(s, _root(wall, s)), Vector2.UP, side, rng.randf_range(0.0, 3.0), minf(wall.height - 0.2, MAX_CLIMB) * rng.randf_range(0.55, 1.0), true, rng, leaves)
			s += roots.randf_range(0.6, 1.4)
	leaves.sort_custom(func(a, b): return a.t < b.t)
	return leaves


## MultiMesh buffer: transform and colour per instance, the colour's alpha the wall's ground height at the leaf's `s`, so
## ivy.gdshader reads the light volumes without reading the ground.
static func bake(wall: WallLayout) -> Dictionary:
	var leaves := grow(wall).filter(func(l: Dictionary) -> bool: return not wall.hides(l.xform.origin))
	var buffer := PackedFloat32Array()
	buffer.resize(leaves.size() * 16)
	var times := PackedFloat32Array()
	times.resize(leaves.size())
	var bounds := AABB(wall.samples[0], Vector3.ZERO)
	for i in leaves.size():
		var x: Transform3D = leaves[i].xform
		var c: Color = leaves[i].color
		var b := x.basis
		var row := [b.x.x, b.y.x, b.z.x, x.origin.x, b.x.y, b.y.y, b.z.y, x.origin.y, b.x.z, b.y.z, b.z.z, x.origin.z, c.r, c.g, c.b, leaves[i].ground]
		for j in 16:
			buffer[i * 16 + j] = row[j]
		times[i] = leaves[i].t
		bounds = bounds.expand(x.origin)
	return {"buffer": buffer, "times": times, "bounds": bounds.grow(0.3)}


static func blocked(wall: WallLayout, s: float, y: float) -> bool:
	if y > wall.standing(s) - 0.2:
		return true
	for o in wall.apertures:
		if o.style == WallLayout.Family.ARCHWAY:
			var half := wall.opening(y, true, o.size)
			if half > 0.0 and absf(wall.offset(s, o.s)) < half + MARGIN:
				return true
		elif absf(wall.offset(s, o.s)) < o.half + WallLayout.LINTEL_EAR + MARGIN and y > o.sill - 0.15 - MARGIN and y < o.head + WallLayout.COURSE + MARGIN:
			return true
	return false


static func _vine(wall: WallLayout, at: Vector2, dir: Vector2, side: float, t: float, reach: float, main: bool, rng: RandomNumberGenerator, leaves: Array[Dictionary]) -> void:
	var top := wall.height - 0.2
	var walked := 0.0
	var branches := 0
	while walked < reach:
		dir = (dir + Vector2(rng.randf_range(-0.45, 0.45), 0.2)).normalized()
		var next := at + dir * STEP
		if blocked(wall, next.x, next.y):
			dir = Vector2(signf(wall.offset(next.x, _nearest_opening(wall, next.x))), 0.35).normalized()
			next = at + dir * STEP
			if blocked(wall, next.x, next.y):
				return
		if next.x < END or next.x > wall.length() - END or next.y > top:
			return
		next.y = maxf(next.y, _root(wall, next.x))
		at = next
		walked += STEP
		t += STEP / RATE
		var young := 1.0 - clampf((reach - walked) / 0.4, 0.0, 1.0)
		leaves.append(_leaf(wall, at, side, t, young, rng))
		if main and branches < MAX_BRANCHES and rng.randf() < 0.3:
			branches += 1
			_vine(wall, at, Vector2(1.0 if rng.randf() < 0.5 else -1.0, 0.7).normalized(), side, t, rng.randf_range(0.6, 1.5), false, rng, leaves)


static func _root(wall: WallLayout, s: float) -> float:
	return 0.02 - wall.plinth_at(s)


static func _nearest_opening(wall: WallLayout, s: float) -> float:
	var best := INF
	for a in wall.apertures.map(func(o): return o.s):
		if best == INF or absf(wall.offset(a, s)) < absf(wall.offset(best, s)):
			best = a
	return best


static func _leaf(wall: WallLayout, at: Vector2, side: float, t: float, young: float, rng: RandomNumberGenerator) -> Dictionary:
	var frame := wall.frame_at(at.x)
	var out: Vector3 = frame.tangent.cross(Vector3.UP) * side
	var down := Vector3.DOWN.rotated(out, rng.randf_range(-HANG, HANG))
	var x := down.cross(out)
	var basis := Basis(x, down, out).rotated(x, rng.randf_range(LIFT.x, LIFT.y))
	var size := rng.randf_range(0.14, 0.23) * lerpf(1.0, 0.6, young)
	var origin: Vector3 = frame.point + Vector3.UP * at.y + out * FACE + frame.tangent * rng.randf_range(-SPREAD, SPREAD)
	var green: Color = GREENS[rng.randi() % GREENS.size()].lerp(YOUNG, young * 0.7) * rng.randf_range(0.8, 1.2)
	return {"xform": Transform3D(basis.scaled_local(Vector3.ONE * size), origin), "color": green, "t": t, "s": at.x, "y": at.y, "side": side, "ground": wall.ground_at(at.x)}
