class_name FloraCover
extends RefCounted

## Far grass for terrain.gdshader: a texel per ground vertex holds its square's clump as a factor on the grass colour,
## premultiplied by presence in alpha, the higher slot winning. Read per vertex it costs the Quest 2 no fragment work,
## where a triangle a clump cost 1.9 ms over the bare meadow from the air and the factor read per fragment 0.2 to 0.4 ms.

## Changes are near the hand, inside the clumps' reach, so the texture may lag them.
const FLUSH_MSEC := 250
const FACTOR_RANGE := 2.0

var image := Image.create(Terrain.VERTS, Terrain.VERTS, false, Image.FORMAT_RGBA8)
var texture := ImageTexture.create_from_image(image)
## By slot.
var looks := PackedColorArray()
var _dirty := {}
var _whole := true
var _kept: Image
var _flushed := -FLUSH_MSEC


func _init(capacity: int) -> void:
	looks.resize(capacity)
	RenderingServer.global_shader_parameter_set(&"flora_grass", texture)


## The factor its tint (meadow.gdshaderinc's blade_top) at canopy height and shade make of the ground's colour, halved.
static func look(color: Color, custom: Color) -> Color:
	var cool: Color = Meadow.GRASS[&"cool_clump"]
	var warm: Color = Meadow.GRASS[&"warm_clump"]
	var tint := cool.lerp(warm, custom.g) / cool.lerp(warm, 0.5)
	var f := (Color.WHITE + (tint - Color.WHITE) * Meadow.CANOPY) * color.r / FACTOR_RANGE
	return Color.hex(Color(f.r, f.g, f.b, 1.0).to_rgba32())


func touch(at: Vector3) -> void:
	_dirty[Terrain.grid_point(at.x, at.z)] = true


## The meadow's own clumps, all standing as kept, painted once for `restore_kept`.
func keep(pool: Flora.Pool) -> void:
	_whole = true
	flush(pool)
	_kept = image.duplicate() as Image


## Every clump but those kept gone, each kept one standing: a wipe's cover, without repainting all 22000.
func restore_kept() -> void:
	image.copy_from(_kept)
	_dirty.clear()
	_whole = false
	texture.update(image)


func flush(pool: Flora.Pool) -> void:
	if not _whole and _dirty.is_empty():
		return
	# Squares are found again a grid square of the pool's at a time; a filled disc repaints faster whole.
	if _whole or _dirty.size() * 16 > pool.size():
		image.fill(Color(0, 0, 0, 0))
		for i in pool.size():
			var p: Flora.Plant = pool.plants[i]
			if _stands(p):
				image.set_pixelv(Terrain.grid_point(p.anchor.x, p.anchor.z), looks[i])
	else:
		var best := {}
		var squares := {}
		var reach := Vector3(Terrain.STEP, 0, Terrain.STEP)
		for t: Vector2i in _dirty:
			best[t] = -1
			var centre := Vector3(t.x * Terrain.STEP - Terrain.SIZE * 0.5, 0, t.y * Terrain.STEP - Terrain.SIZE * 0.5)
			var lo := Flora.Pool.square(centre - reach)
			var hi := Flora.Pool.square(centre + reach)
			for j in range(lo.y, hi.y + 1):
				for i in range(lo.x, hi.x + 1):
					squares[Vector2i(i, j)] = true
		for square: Vector2i in squares:
			for slot: int in pool.in_square(square):
				var t := Terrain.grid_point(pool.anchors[slot].x, pool.anchors[slot].z)
				if best.has(t) and slot > best[t] and _stands(pool.plants[slot]):
					best[t] = slot
		for t: Vector2i in best:
			image.set_pixelv(t, looks[best[t]] if best[t] >= 0 else Color(0, 0, 0, 0))
	_whole = false
	_dirty.clear()
	texture.update(image)
	_flushed = Time.get_ticks_msec()


func settle(pool: Flora.Pool) -> void:
	if Time.get_ticks_msec() - _flushed >= FLUSH_MSEC:
		flush(pool)


func _stands(p: Flora.Plant) -> bool:
	return p != null and p.shown() and p.drawn and not p.rock
