class_name Terrain
extends RefCounted

## A stroke's live hump is this player's preview, not the garden: only `shown_at` and what asks for `shown` see it.

const SIZE := 160.0
const STEP := 1.0
const CELLS := int(SIZE / STEP)
const VERTS := CELLS + 1
const ALL := Rect2i(0, 0, VERTS, VERTS)
const NO_HUMP := Vector4(0, 0, 1, 0)
## Metres either side of zero: past any hand's pull, inside what half-float heights carry.
const RELIEF := 10000.0
## The lake's surface: the meadow runs down under it all round, behind its hills but for the SHORES.
const LAKE := -0.3
## Metres the bank runs out from the edge, down to BANK_FOOT, where Mountains' lake bed begins.
const BANK := 10.0
const BANK_FOOT := LAKE - 2.0
## Metres from the middle: where the hills round the meadow begin and where they stand whole, and a shore's sill with
## them; from there a shore runs down, to be level with the meadow at BEACH.
const HILLS := Vector2(34.0, 76.0)
const BEACH := 92.0
## The height the meadow comes to at a shore: high enough to hold it as a bowl, so water poured on the rim still fills
## it, and low enough to see the lake over from the middle.
const SILL := 0.8
## Which way no hill stands before the lake, in radians from +x toward +z: ahead of the starting view, and where the
## sun goes down over the water. SHORE_WIDTH: how far round each opens, from a hill's foot to its full height.
const SHORES: Array[float] = [-1.36, 0.33]
const SHORE_WIDTH := Vector2(0.24, 0.8)
## Where a command may place anything; the same on every machine, unlike bounds(), which grows with what each has shown.
const ROOM := AABB(Vector3(-SIZE * 0.5 - BANK, -RELIEF - 30.0, -SIZE * 0.5 - BANK), Vector3(SIZE + 2.0 * BANK, 2.0 * RELIEF + 60.0, SIZE + 2.0 * BANK))
## Steepness (1 - normal.y) over which the terrain shader's rock rises; no grass or flower stands from .x on (Flora).
const ROCK := Vector2(0.36, 0.48)

var _heights := base_heights()
var first_heights := _heights.duplicate()
## The first ground's steepness, block tops and texture, once shown: laying all of it again point by point held a Steam
## Deck's frame on a wipe.
var _first := {}
var _steep := _steeps()
## Per hand, not yet baked into the heights, so a stroke never rewrites the grid: centre x, z, radius, lift.
var _humps: Array[Vector4] = [NO_HUMP, NO_HUMP]
const NO_HUMPS: Array[Vector4] = []
var water_revision := 0
var heights_revision := 0
var _hump_moves := 0
const BLOCK := 8
const BLOCKS := ceili(float(CELLS) / BLOCK)
## Each BLOCK by BLOCK cells' highest height, edge vertices shared with the next, so a ray skips a block above it.
var _tops := _block_tops()
const NO_WATER := -100.0
## Per grid point, the pond surface (Water); NO_WATER where none reaches.
var _water := _no_water()
var _dry := _no_water()
## Below the -0.5 the terrain shader smooths from, so a shore's bank fades out before the next grid point.
const DRY := -0.6
var _water_image: Image
var _water_texture: ImageTexture
var _image: Image
var _texture: ImageTexture
## Ground extremes; _low and _high (bounds()) grow past them in strides so lifted boxes are refitted seldom.
var _floor: float = Array(_heights).min()
var _crest: float = Array(_heights).max()
var _low := _floor
var _high := _crest
var _lifted := {}
var _half := PackedByteArray([0, 0])


static func flat(_x: float, _z: float) -> float:
	return 0.0


static func base_heights() -> PackedFloat32Array:
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.018
	noise.fractal_octaves = 3
	var out := PackedFloat32Array()
	out.resize(VERTS * VERTS)
	for j in VERTS:
		for i in VERTS:
			var x := -SIZE * 0.5 + i * STEP
			var z := -SIZE * 0.5 + j * STEP
			var r := Vector2(x, z).length()
			var rolling := noise.get_noise_2d(x, z) * 1.6 + sin(x * 0.045) * cos(z * 0.06) * 0.7
			var shore := shore_at(atan2(z, x))
			var rim := smoothstep(HILLS.x, HILLS.y, r)
			var hills := rim * (7.0 + noise.get_noise_2d(z * 1.7, x * 1.7) * 2.5) * (1.0 - shore)
			out[j * VERTS + i] = lerpf(rolling, SILL * rim * smoothstep(BEACH, HILLS.y, r), shore * smoothstep(0.0, 0.5, rim)) + hills
	return out


## 1 toward a shore, 0 where hills stand.
static func shore_at(azimuth: float) -> float:
	var out := 0.0
	for s in SHORES:
		out = maxf(out, smoothstep(SHORE_WIDTH.y, SHORE_WIDTH.x, absf(angle_difference(azimuth, s))))
	return out


## Radians round the meadow from a shore to the hills across it, a little off PI: the trees moved there stand clear of
## the others, seen from the start.
const ACROSS := 3.24


## `azimuth`, or across the meadow from it when that way lies open to the lake.
static func off_shore(azimuth: float) -> float:
	return azimuth + ACROSS if shore_at(azimuth) > 0.5 else azimuth


func up_at(at: Vector3, e: float) -> Vector3:
	return Vector3(height_at(at.x - e, at.z) - height_at(at.x + e, at.z), 2.0 * e, height_at(at.x, at.z - e) - height_at(at.x, at.z + e)).normalized()


## Bilinear, as the GPU filters it; a live hump is sampled on the same grid points, so baking it moves nothing.
func height_at(x: float, z: float) -> float:
	return _height(x, z, _heights, NO_HUMPS)


func shown_at(x: float, z: float) -> float:
	return _height(x, z, _heights, _humps)


func steep_at(x: float, z: float) -> float:
	return _height(x, z, _steep, NO_HUMPS)


func rock_at(x: float, z: float) -> bool:
	return steep_at(x, z) >= ROCK.x


func _steeps() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(VERTS * VERTS)
	for j in VERTS:
		for i in VERTS:
			out[j * VERTS + i] = 1.0 - _normal(i, j).y
	return out


## For a worker thread. Not the live arrays: a write while a copy shares one may free the old memory under the reader.
func held_height(shown := false) -> Callable:
	return _height.bind(_heights.duplicate(), _humps.duplicate() if shown else NO_HUMPS)


func held_water(shown := false) -> Callable:
	return _height.bind(_heights.duplicate(), _humps.duplicate() if shown else NO_HUMPS, _water.duplicate())


## With `water`, the pond surface: a point no pond reaches reads NO_WATER under its ground, so dug ground stays dry.
static func _height(x: float, z: float, heights: PackedFloat32Array, humps: Array[Vector4], water := PackedFloat32Array()) -> float:
	var u := clampf((x + SIZE * 0.5) / STEP, 0.0, CELLS - 0.001)
	var v := clampf((z + SIZE * 0.5) / STEP, 0.0, CELLS - 0.001)
	var i := int(u)
	var j := int(v)
	var k := j * VERTS + i
	var a := heights[k]
	var b := heights[k + 1]
	var c := heights[k + VERTS]
	var d := heights[k + VERTS + 1]
	for hump in humps:
		if hump.w != 0.0:
			a += _lift(hump, i, j)
			b += _lift(hump, i + 1, j)
			c += _lift(hump, i, j + 1)
			d += _lift(hump, i + 1, j + 1)
	if not water.is_empty():
		a = _wet(water[k], a)
		b = _wet(water[k + 1], b)
		c = _wet(water[k + VERTS], c)
		d = _wet(water[k + VERTS + 1], d)
	return lerpf(lerpf(a, b, u - i), lerpf(c, d, u - i), v - j)


static func _wet(level: float, ground: float) -> float:
	return ground + NO_WATER if level == NO_WATER else level


static func _no_water() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(VERTS * VERTS)
	out.fill(NO_WATER)
	return out


func revision() -> int:
	return heights_revision + water_revision


func shown_revision() -> int:
	return revision() + _hump_moves


func dry_water() -> void:
	_water.fill(NO_WATER)
	_water_image = Image.create_empty(VERTS, VERTS, false, Image.FORMAT_RH)
	_water_image.fill(Color(DRY, 0, 0))
	_water_texture = ImageTexture.create_from_image(_water_image)
	RenderingServer.global_shader_parameter_set(&"water_depth", _water_texture)
	water_revision += 1


func water_levels() -> PackedFloat32Array:
	return _water.duplicate()


func set_water(levels: PackedFloat32Array, image: Image) -> void:
	_water = levels
	_water_image = image
	_water_texture.update(_water_image)
	water_revision += 1


## Shaders read depth, not level: depth filters smoothly into dry ground, a level would drop off a cliff to NO_WATER.
## DRY off the grid points `wet`. Reads no shared state, so any thread may run it.
static func depth_image(levels: PackedFloat32Array, heights: PackedFloat32Array, wet: PackedInt32Array) -> Image:
	var depth := PackedFloat32Array()
	depth.resize(levels.size())
	depth.fill(DRY)
	for k in wet:
		if levels[k] != NO_WATER:
			depth[k] = maxf(levels[k] - heights[k], DRY)
	var image := Image.create_from_data(VERTS, VERTS, false, Image.FORMAT_RF, depth.to_byte_array())
	image.convert(Image.FORMAT_RH)
	return image


func _depth(k: int) -> float:
	return DRY if _water[k] == NO_WATER else maxf(_water[k] - _heights[k], DRY)


## Bilinear as water.gdshaderinc reads it; DRY where no pond reaches.
func depth_at(x: float, z: float) -> float:
	var u := clampf((x + SIZE * 0.5) / STEP, 0.0, CELLS - 0.001)
	var v := clampf((z + SIZE * 0.5) / STEP, 0.0, CELLS - 0.001)
	var i := int(u)
	var j := int(v)
	var k := j * VERTS + i
	return lerpf(lerpf(_depth(k), _depth(k + 1), u - i), lerpf(_depth(k + VERTS), _depth(k + VERTS + 1), u - i), v - j)


## Far below the ground where no pond is.
func water_at(x: float, z: float) -> float:
	return _height(x, z, _heights, NO_HUMPS, _water)


func ground(x: float, z: float) -> Vector3:
	return Vector3(x, height_at(x, z), z)


## Null on a miss.
func raycast(origin: Vector3, dir: Vector3, max_dist := INF) -> Variant:
	max_dist = minf(max_dist, exit_along(origin, dir))
	var step := 0.25
	var prev := 0.0
	var t := 0.0
	while true:
		var end := minf(t + BLOCK * STEP, max_dist)
		if _above(origin + dir * t, origin + dir * end):
			prev = end
			t = end
		else:
			while true:
				var p := origin + dir * t
				if p.y <= height_at(p.x, p.z):
					var lo := prev
					var hi := t
					for i in 12:
						var mid := (lo + hi) * 0.5
						var q := origin + dir * mid
						if q.y <= height_at(q.x, q.z):
							hi = mid
						else:
							lo = mid
					return origin + dir * hi
				prev = t
				if t >= end:
					break
				t = minf(t + step * (1.0 + t * 0.03), end)
		if t >= max_dist:
			return null
	return null


func _above(a: Vector3, b: Vector3) -> bool:
	var lo := _block_of(minf(a.x, b.x), minf(a.z, b.z))
	var hi := _block_of(maxf(a.x, b.x), maxf(a.z, b.z))
	var top := -INF
	for j in range(lo.y, hi.y + 1):
		for i in range(lo.x, hi.x + 1):
			top = maxf(top, _tops[j * BLOCKS + i])
	return minf(a.y, b.y) > top


static func _block_of(x: float, z: float) -> Vector2i:
	var u := clampf((x + SIZE * 0.5) / STEP, 0.0, CELLS - 0.001)
	var v := clampf((z + SIZE * 0.5) / STEP, 0.0, CELLS - 0.001)
	return Vector2i(int(u) / BLOCK, int(v) / BLOCK)


func _block_tops() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(BLOCKS * BLOCKS)
	for bj in BLOCKS:
		for bi in BLOCKS:
			out[bj * BLOCKS + bi] = _top(bi, bj)
	return out


func _raise_tops(cells: Rect2i) -> void:
	var lo := Vector2i(maxi(cells.position.x - 1, 0), maxi(cells.position.y - 1, 0)) / BLOCK
	var hi := Vector2i(mini(cells.end.x - 1, CELLS - 1), mini(cells.end.y - 1, CELLS - 1)) / BLOCK
	for bj in range(lo.y, hi.y + 1):
		for bi in range(lo.x, hi.x + 1):
			_tops[bj * BLOCKS + bi] = _top(bi, bj)


func _top(bi: int, bj: int) -> float:
	var top := -INF
	for j in range(bj * BLOCK, mini(bj * BLOCK + BLOCK, CELLS) + 1):
		for i in range(bi * BLOCK, mini(bi * BLOCK + BLOCK, CELLS) + 1):
			top = maxf(top, _heights[j * VERTS + i])
	return top


func exit_along(origin: Vector3, dir: Vector3) -> float:
	var box := bounds()
	var t := INF
	for axis in 3:
		if dir[axis] > 0.0:
			t = minf(t, (box.end[axis] - origin[axis]) / dir[axis])
		elif dir[axis] < 0.0:
			t = minf(t, (box.position[axis] - origin[axis]) / dir[axis])
	return maxf(t, 0.0)


## INF if the ray never leaves over the map's side, 0 if it is past it.
static func side_along(origin: Vector3, dir: Vector3) -> float:
	var t := INF
	for axis in [0, 2]:
		if dir[axis] != 0.0:
			t = minf(t, (signf(dir[axis]) * SIZE * 0.5 - origin[axis]) / dir[axis])
	return maxf(t, 0.0)


static func cells_around(x: float, z: float, radius: float) -> Rect2i:
	var lo := Vector2i(floori((x - radius + SIZE * 0.5) / STEP), floori((z - radius + SIZE * 0.5) / STEP))
	var hi := Vector2i(ceili((x + radius + SIZE * 0.5) / STEP), ceili((z + radius + SIZE * 0.5) / STEP))
	return Rect2i(lo, hi - lo + Vector2i.ONE).intersection(ALL)


static func grid_point(x: float, z: float) -> Vector2i:
	return Vector2i(clampi(roundi((x + SIZE * 0.5) / STEP), 0, CELLS), clampi(roundi((z + SIZE * 0.5) / STEP), 0, CELLS))


func downhill(g: Vector2i) -> Vector2i:
	while true:
		var next := g
		for o in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			var n: Vector2i = g + o
			if n.x >= 0 and n.y >= 0 and n.x < VERTS and n.y < VERTS and _heights[n.y * VERTS + n.x] < _heights[next.y * VERTS + next.x]:
				next = n
		if next == g:
			return g
		g = next
	return g


## World x, z.
static func grid_xz(g: Vector2i) -> Vector2:
	return Vector2(g) * STEP - Vector2.ONE * SIZE * 0.5


## The world rectangle whose ground `cells` decide.
static func world_rect(cells: Rect2i) -> Rect2:
	return Rect2(Vector2(cells.position - Vector2i.ONE) * STEP - Vector2.ONE * SIZE * 0.5, Vector2(cells.size + Vector2i.ONE) * STEP)


static func bell(t: float) -> float:
	if t >= 1.0:
		return 0.0
	var s := 1.0 - t * t
	return s * s * s


static func _lift(hump: Vector4, i: int, j: int) -> float:
	return hump.w * bell(Vector2(-SIZE * 0.5 + i * STEP - hump.x, -SIZE * 0.5 + j * STEP - hump.y).length() / hump.z)


func set_hump(slot: int, x: float, z: float, radius: float, lift: float) -> void:
	_humps[slot] = Vector4(x, z, maxf(radius, STEP), lift)
	_hump_moves += 1
	_fit()
	_share_humps()


func clear_hump(slot: int) -> void:
	set_hump(slot, 0, 0, 1, 0)


func _share_humps() -> void:
	RenderingServer.global_shader_parameter_set(&"ground_humps", Projection(_humps[0], _humps[1], NO_HUMP, NO_HUMP))


func raised(cells: Rect2i, slot: int) -> PackedFloat32Array:
	var out := read(cells)
	var n := 0
	for j in range(cells.position.y, cells.end.y):
		for i in range(cells.position.x, cells.end.x):
			out[n] = clampf(out[n] + _lift(_humps[slot], i, j), -RELIEF, RELIEF)
			n += 1
	return out


func read(cells: Rect2i) -> PackedFloat32Array:
	if cells == ALL:
		return _heights.duplicate()
	var out := PackedFloat32Array()
	out.resize(cells.size.x * cells.size.y)
	var n := 0
	for j in range(cells.position.y, cells.end.y):
		for i in range(cells.position.x, cells.end.x):
			out[n] = _heights[j * VERTS + i]
			n += 1
	return out


## Whether the ground lies as it was first laid.
func first() -> bool:
	return _heights == first_heights


## Returns all the ground it can have turned to rock or from it.
func write(cells: Rect2i, values: PackedFloat32Array) -> Rect2:
	if cells == ALL and values == first_heights and not _first.is_empty():
		_heights = first_heights.duplicate()
		_steep = _first.steep.duplicate()
		_tops = _first.tops.duplicate()
		heights_revision += 1
		_image.copy_from(_first.image)
		_texture.update(_image)
		_sync_water(ALL)
		return world_rect(ALL)
	var n := 0
	for j in range(cells.position.y, cells.end.y):
		for i in range(cells.position.x, cells.end.x):
			_heights[j * VERTS + i] = values[n]
			_floor = minf(_floor, values[n])
			_crest = maxf(_crest, values[n])
			n += 1
	_raise_tops(cells)
	heights_revision += 1
	_fit()
	var rock := _sync(cells)
	return world_rect(rock) if rock.has_area() else Rect2()


## Per grid point: red the half-float height, blue its rounding residue, green and alpha the normal's x and z. Only
## 16-bit float textures filter on every Vulkan device; red plus blue filters to the height itself, true to a fraction of
## a millimetre on ground a kilometre high.
func install() -> void:
	_image = Image.create_empty(VERTS, VERTS, false, Image.FORMAT_RGBAH)
	_texture = ImageTexture.create_from_image(_image)
	_sync(ALL)
	if first():
		_first = {"steep": _steep.duplicate(), "tops": _tops.duplicate(), "image": _image.duplicate()}
	RenderingServer.global_shader_parameter_set(&"ground_height", _texture)
	RenderingServer.global_shader_parameter_set(&"ground_grid", Vector3(-SIZE * 0.5, STEP, VERTS))
	_share_humps()


func bounds() -> AABB:
	var low := minf(_low, BANK_FOOT) - 2.0
	return AABB(Vector3(-SIZE * 0.5 - BANK, low, -SIZE * 0.5 - BANK), Vector3(SIZE + 2.0 * BANK, _high - low + 30.0, SIZE + 2.0 * BANK))


## `target` is a GeometryInstance3D or MultiMesh; `box` spans bounds()' heights and is kept spanning them as they grow.
func lift(target: Object, box: AABB) -> void:
	target.custom_aabb = box
	_lifted[target.get_instance_id()] = weakref(target)


func _fit() -> void:
	var low := _floor
	var high := _crest
	for hump in _humps:
		low += minf(hump.w, 0.0)
		high += maxf(hump.w, 0.0)
	if low >= _low and high <= _high:
		return
	var stride := maxf(8.0, (high - low) * 0.5)
	var down := low - stride - _low if low < _low else 0.0
	var up := high + stride - _high if high > _high else 0.0
	_low += down
	_high += up
	for id: int in _lifted.keys():
		var target: Object = _lifted[id].get_ref()
		if target == null:
			_lifted.erase(id)
			continue
		var box: AABB = target.custom_aabb
		box.position.y += down
		box.size.y += up - down
		target.custom_aabb = box


## Must match ground_normal in ground.gdshaderinc.
func _normal(i: int, j: int) -> Vector3:
	var row := j * VERTS
	var dx := _heights[row + mini(i + 1, CELLS)] - _heights[row + maxi(i - 1, 0)]
	var dz := _heights[mini(j + 1, CELLS) * VERTS + i] - _heights[maxi(j - 1, 0) * VERTS + i]
	return Vector3(-dx, 2.0 * STEP, -dz).normalized()


## Returns the grid points that were or are steep as rock.
func _sync(cells: Rect2i) -> Rect2i:
	var shown := _image != null
	# A normal reads its neighbours' heights, so it changes a step past the edit too.
	var around := cells.grow(1).intersection(ALL)
	var rock := Rect2i()
	for j in range(around.position.y, around.end.y):
		for i in range(around.position.x, around.end.x):
			var n := _normal(i, j)
			if maxf(_steep[j * VERTS + i], 1.0 - n.y) >= ROCK.x:
				var point := Rect2i(i, j, 1, 1)
				rock = rock.merge(point) if rock.has_area() else point
			_steep[j * VERTS + i] = 1.0 - n.y
			if shown:
				var h := _heights[j * VERTS + i]
				_half.encode_half(0, h)
				var hi := _half.decode_half(0)
				_image.set_pixel(i, j, Color(hi, n.x, h - hi, n.z))
	if shown:
		_texture.update(_image)
		_sync_water(cells)
	return rock


func _sync_water(cells: Rect2i) -> void:
	if _water_image == null or _water == _dry:
		return
	var wet := false
	for j in range(cells.position.y, cells.end.y):
		for i in range(cells.position.x, cells.end.x):
			if _water[j * VERTS + i] != NO_WATER:
				_water_image.set_pixel(i, j, Color(_depth(j * VERTS + i), 0, 0))
				wet = true
	if wet:
		_water_texture.update(_water_image)


const CHUNK_CELLS := 16
const CHUNKS := CELLS / CHUNK_CELLS
## Finest first; Meadow picks one by the chunk's distance from the eye.
const LODS: Array[int] = [1, 2, 4]
## Cells: the coarsest LOD's cell, so no triangle spans two tiles and Meadow draws each tile in one shader or the other.
const TILE := 4
const TILES := CELLS / TILE
const CHUNK_TILES := CHUNK_CELLS / TILE


## [mesh arrays, per tile row by row its triangle indices]; the edge keeps a vertex every STEP, so neighbours meet.
static func chunk_parts(ci: int, cj: int, k: int) -> Array:
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var lists: Array[Array] = []
	for t in CHUNK_TILES * CHUNK_TILES:
		lists.append([])
	var index := {}
	var vertex := func(key: Vector2i) -> int:
		if not index.has(key):
			var x := -SIZE * 0.5 + key.x * STEP * 0.5
			var z := -SIZE * 0.5 + key.y * STEP * 0.5
			colors.append(_dryness(x, z))
			vertices.append(Vector3(x, 0, z))
			index[key] = index.size()
		return index[key]
	var i0 := ci * CHUNK_CELLS
	var j0 := cj * CHUNK_CELLS
	var n := CHUNK_CELLS / k
	for b in n:
		for a in n:
			var i := i0 + a * k
			var j := j0 + b * k
			var tile := lists[(b * k / TILE) * CHUNK_TILES + a * k / TILE]
			var corners: Array[Vector2i] = [Vector2i(i, j), Vector2i(i + k, j), Vector2i(i + k, j + k), Vector2i(i, j + k)]
			if k == 1 or (a > 0 and b > 0 and a < n - 1 and b < n - 1):
				var q: Array[int] = []
				for c in corners:
					q.append(vertex.call(c * 2))
				tile.append_array([q[0], q[1], q[3], q[1], q[2], q[3]])
				continue
			var loop: Array[int] = []
			for side in 4:
				var from := corners[side]
				var to := corners[(side + 1) % 4]
				var on_edge := (from.x == to.x and (from.x == i0 or from.x == i0 + CHUNK_CELLS)) or (from.y == to.y and (from.y == j0 or from.y == j0 + CHUNK_CELLS))
				var steps := k if on_edge else 1
				for t in steps:
					loop.append(vertex.call((from + (to - from) * t / steps) * 2))
			var centre: int = vertex.call(Vector2i(i, j) * 2 + Vector2i(k, k))
			for t in loop.size():
				tile.append_array([centre, loop[t], loop[(t + 1) % loop.size()]])
	var tiles: Array[PackedInt32Array] = []
	for list in lists:
		tiles.append(PackedInt32Array(list))
	var arrays := Meshes.level(vertices)
	arrays[Mesh.ARRAY_COLOR] = colors
	return [arrays, tiles]


## Only the tiles whose byte in `keep` is set, every tile without `keep`; null when none.
static func part_mesh(parts: Array, keep := PackedByteArray()) -> ArrayMesh:
	var indices := PackedInt32Array()
	var tiles: Array[PackedInt32Array] = parts[1]
	for t in tiles.size():
		if keep.is_empty() or keep[t] != 0:
			indices.append_array(tiles[t])
	if indices.is_empty():
		return null
	var arrays: Array = parts[0].duplicate()
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## One byte per tile, row by row: set within three steps of a wet grid point, past the reach of the shader's pond_near.
func wet_tiles() -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(TILES * TILES)
	if _water == _dry:
		return out
	for k in _water.size():
		if _water[k] == NO_WATER:
			continue
		var i := k % VERTS
		var j := k / VERTS
		for tj in range(maxi(j - 3, 0) / TILE, mini((j + 3) / TILE, TILES - 1) + 1):
			for ti in range(maxi(i - 3, 0) / TILE, mini((i + 3) / TILE, TILES - 1) + 1):
				out[tj * TILES + ti] = 1
	return out


static func _ground_vertex(st: SurfaceTool, at: Vector3) -> void:
	st.set_color(_dryness(at.x, at.z))
	st.set_normal(Vector3.UP)
	st.add_vertex(at)


## Red: the meadow grass's dryness.
static func _dryness(x: float, z: float) -> Color:
	return Color(FloraLayout.dryness(Vector3(x, 0, z)), 0, 0)


## As `chunk_parts` lays it: per cell two flat triangles split (i + 1, j) to (i, j + 1), unlike bilinear `height_at`.
static func drawn(x: float, z: float, ground: Callable) -> float:
	var i := floorf(x / STEP) * STEP
	var j := floorf(z / STEP) * STEP
	var u := x / STEP - i / STEP
	var v := z / STEP - j / STEP
	var b: float = ground.call(i + STEP, j)
	var c: float = ground.call(i, j + STEP)
	if u + v <= 1.0:
		var a: float = ground.call(i, j)
		return a + (b - a) * u + (c - a) * v
	var d: float = ground.call(i + STEP, j + STEP)
	return d + (c - d) * (1.0 - u) + (b - d) * (1.0 - v)


static func bank_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim := edge(0.0)
	for p in rim:
		_ground_vertex(st, Vector3(p.x, 0, p.y))
	for p in edge(BANK):
		_ground_vertex(st, Vector3(p.x, BANK_FOOT, p.y))
	var n := rim.size()
	for k in n:
		var a := k
		var b := (k + 1) % n
		var c := n + k
		var d := n + (k + 1) % n
		st.add_index(a); st.add_index(c); st.add_index(b)
		st.add_index(b); st.add_index(c); st.add_index(d)
	return st.commit()


## A STEP apart from the -x, -z corner, each pushed `out` metres from the centre.
static func edge(out: float) -> PackedVector2Array:
	var half := SIZE * 0.5
	var points := PackedVector2Array()
	for side in 4:
		for k in CELLS:
			var t := -half + k * STEP
			var p: Vector2 = [Vector2(t, -half), Vector2(half, t), Vector2(-t, half), Vector2(-half, -t)][side]
			points.append(p * ((half + out) / half))
	return points

