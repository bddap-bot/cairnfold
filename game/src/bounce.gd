class_name Bounce
extends Bake

## Light the built garden gives back, as the global bounce_volume (bounce.gdshaderinc): a probe per ground cell in
## LAYERS a metre apart following the ground. Alpha is the share of sky a probe sees past the builds, scaling ambient
## light; RGB is sunlight thrown back by the sunlit stone it sees, added to it. Inside a closed room both also hold the
## room's interreflected light.
##
## The same worker lays every build's and crown's shadow on the ground (ground_shade), which the ground takes where the
## sun casts none (Look.shade_ground).
##
## Builds are read as a height field, one span per column (bottom, top, mean colour): walls, towers and houses stand
## straight up, and an overhang leaves the air under it open.

const LAYERS := 12
const CELLS := Terrain.CELLS
const AREA := Rect2i(0, 0, CELLS, CELLS)
const AZIMUTHS := 8
const REACH := 6
## Columns walked toward the sun to find whether a face is in shadow.
const SUN_WALK := 12
## Stones are grey before the palette tints them; light off them is taken this bright.
const ALBEDO := 0.75
## Bounce is stored this many times over, for precision in a byte: it rarely passes a third of the sun.
const ENCODE := 2.0
## A probe's own column counts only where its lowest piece stands this far over the ground: a roof over a floor.
const HANGING := 0.5
## How far over a room's half-layer margin its probes stay as dark as the room: a face under the roof reads half a
## metre out between layers a metre apart, so a probe less than a layer over the roof would light it. A roof's
## covering reads over them (read_over_cover).
const OVER_ROOF := 0.5
## Metres a laid shadow runs at most, so a sun at the horizon leaves the meadow light.
const SHADE_REACH := 24.0
const SOFT: PackedByteArray = [16, 32, 16, 32, 64, 32, 16, 32, 16]

var texture := ImageTexture3D.new()
## Owner id -> the columns it fills: column -> [bottom, top, colour]. Worker-side while a solve runs.
var _owners := {}
var _bottoms := PackedFloat32Array()
var _tops := PackedFloat32Array()
var _colors := PackedColorArray()
## Owner id -> [instance buffers, strides], placed since the last solve began.
var _pending := {}
var _rooms := Lamps.Rooms.new()
## Ground whose rooms changed since the last solve began.
var _enclosed: Array[Rect2] = []
var _sun := Vector3.UP
var _relight := false
var _layers: Array[Image] = []
var shade := ImageTexture.create_from_image(Image.create(CELLS, CELLS, false, Image.FORMAT_R8))
## Trees and bushes as ellipsoids: the middle's x, its height over the ground, its z, and half the crown's width.
var _crowns := PackedVector4Array()
var _crowns_moved := false


func _init() -> void:
	_bottoms.resize(CELLS * CELLS)
	_bottoms.fill(INF)
	_tops.resize(CELLS * CELLS)
	_tops.fill(-INF)
	_colors.resize(CELLS * CELLS)
	for k in LAYERS:
		var img := Image.create(CELLS, CELLS, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 1))
		_layers.append(img)
	texture.create(Image.FORMAT_RGBA8, CELLS, CELLS, LAYERS, false, _layers)


func install() -> void:
	RenderingServer.global_shader_parameter_set(&"bounce_volume", texture)
	RenderingServer.global_shader_parameter_set(&"ground_shade", shade)
	RenderingServer.global_shader_parameter_set(&"bounce_grid", Vector3(-Terrain.SIZE * 0.5, Terrain.SIZE, LAYERS))


static func column(x: float, z: float) -> Vector2i:
	return Vector2i(floori((x + Terrain.SIZE * 0.5) / Terrain.STEP), floori((z + Terrain.SIZE * 0.5) / Terrain.STEP))


static func column_centre(i: int, j: int) -> Vector2:
	return Vector2(-Terrain.SIZE * 0.5 + (i + 0.5) * Terrain.STEP, -Terrain.SIZE * 0.5 + (j + 0.5) * Terrain.STEP)


static func probe_centre(i: int, j: int, k: int, ground: PackedFloat32Array) -> Vector3:
	var c := column_centre(i, j)
	return Vector3(c.x, ground[j * CELLS + i] + k + 0.5, c.y)


## rgb bounce as stored (times ENCODE), alpha sky seen.
func probe(x: float, z: float, layer: int) -> Color:
	var c := column(x, z)
	return _layers[layer].get_pixel(c.x, c.y)


func sky_at(p: Vector3) -> float:
	var c := column(p.x, p.z)
	if not AREA.has_point(c):
		return 1.0
	var layer := clampi(floori(p.y - terrain.height_at(p.x, p.z)), 0, LAYERS - 1)
	return _layers[layer].get_pixel(c.x, c.y).a


## The columns pieces fill, from instance buffers (Masonry.Kind: origin at 3, 7 and 11, the basis's row of
## heights at 4 to 6, colour at 12) of the given strides. A piece is a unit box under its transform.
static func columns(buffers: Array[PackedFloat32Array], strides: PackedInt32Array) -> Dictionary:
	var out := {}
	for b in buffers.size():
		var buf := buffers[b]
		for i in range(0, buf.size(), strides[b]):
			var c := column(buf[i + 3], buf[i + 11])
			if not AREA.has_point(c):
				continue
			var half := 0.5 * (absf(buf[i + 4]) + absf(buf[i + 5]) + absf(buf[i + 6]))
			var color := Color(buf[i + 12], buf[i + 13], buf[i + 14])
			if out.has(c):
				var e: Array = out[c]
				e[0] = minf(e[0], buf[i + 7] - half)
				e[1] = maxf(e[1], buf[i + 7] + half)
				e[2] += color
				e[3] += 1
			else:
				out[c] = [buf[i + 7] - half, buf[i + 7] + half, color, 1]
	var cols := {}
	for c in out:
		var e: Array = out[c]
		cols[c] = [e[0], e[1], e[2] / e[3]]
	return cols


## `owner`'s pieces as Masonry places them; empty once it is gone.
func place(owner: int, buffers: Array[PackedFloat32Array], strides: PackedInt32Array) -> void:
	_pending[owner] = [buffers, strides]


## `light` is colour times strength; bounce off faces is solved again only when the sun moves.
func set_sun(toward_sun: Vector3, light: Color) -> void:
	RenderingServer.global_shader_parameter_set(&"bounce_light", light / ENCODE)
	if toward_sun.is_equal_approx(_sun):
		return
	_sun = toward_sun
	_relight = true


## Share the rooms already derived for lantern occlusion; the column approximation cannot distinguish a
## roof and wall in one cell, so it must not invent sky through that solid shell. Only the probes near `moved` change.
func enclose(rooms: Lamps.Rooms, moved: Array[Rect2]) -> void:
	_rooms = rooms
	_enclosed.append_array(moved)


func lay_crowns(crowns: PackedVector4Array) -> void:
	_crowns = crowns
	_crowns_moved = true


func _next() -> Callable:
	if _ground_moved():
		_relight = true
	if _pending.is_empty() and not _relight and _enclosed.is_empty() and not _crowns_moved:
		return Callable()
	var job := {"pending": _pending, "sun": _sun, "relight": _relight, "heights": terrain.read(Terrain.ALL), "rooms": _rooms, "enclosed": _enclosed, "crowns": _crowns}
	_pending = {}
	_relight = false
	_enclosed = []
	_crowns_moved = false
	return _work.bind(job)


func _take(out: Dictionary) -> void:
	shade.update(Image.create_from_data(CELLS, CELLS, false, Image.FORMAT_R8, out.shade))
	if out.has("layers"):
		var area: Rect2i = out.area
		for k in LAYERS:
			var region := Image.create_from_data(area.size.x, area.size.y, false, Image.FORMAT_RGBA8, out.layers[k])
			_layers[k].blit_rect(region, Rect2i(Vector2i.ZERO, area.size), area.position)
		texture.update(_layers)


## On the worker. A probe sees columns REACH out, whose faces are shaded by columns SUN_WALK beyond them, so every
## probe that near a change is solved again.
func _work(job: Dictionary) -> Dictionary:
	var changed := {}
	for owner: int in job.pending:
		var cols := columns(job.pending[owner][0], job.pending[owner][1])
		changed.merge(_owners.get(owner, {}))
		changed.merge(cols)
		if cols.is_empty():
			_owners.erase(owner)
		else:
			_owners[owner] = cols
	for c in changed:
		_refill(c)
	if job.relight:
		for o in _owners.values():
			changed.merge(o)
	for rect: Rect2 in job.enclosed:
		var footprint := rect.grow(Terrain.STEP * 0.5)
		var a := column(footprint.position.x, footprint.position.y)
		var b := column(footprint.end.x, footprint.end.y)
		for z in range(a.y, b.y + 1):
			for x in range(a.x, b.x + 1):
				changed[Vector2i(x, z)] = true
	var ground := grounds(job.heights)
	var laid := shadows(_bottoms, _tops, ground, job.crowns, job.sun)
	if changed.is_empty():
		return {"shade": laid}
	var area := Rect2i(changed.keys()[0], Vector2i.ONE)
	for c in changed:
		area = area.expand(c).expand(c + Vector2i.ONE)
	area = area.grow(REACH + SUN_WALK).intersection(AREA)
	var result := solve(_bottoms, _tops, _colors, ground, job.sun, area)
	enclose_probes(result, ground, job.rooms, _colors, job.sun)
	result.shade = laid
	return result


## The height field cannot tell a shell's inside from its sunlit outside, so each opening's projected solid angle
## bounds sky and sunlight inside, and what comes in lights the room evenly (interreflected).
static func enclose_probes(result: Dictionary, ground: PackedFloat32Array, rooms: Lamps.Rooms, colors: PackedColorArray, sun: Vector3) -> void:
	var area: Rect2i = result.area
	var visited := {}
	for members: Array in rooms.covered:
		var portals := []
		for m: Lamps.Room in members:
			portals.append_array(m.openings)
		var fill := interreflected(members, colors, sun)
		for room: Lamps.Room in members:
			var footprint := room.rect.grow(Terrain.STEP * 0.5)
			var a := column(footprint.position.x, footprint.position.y)
			var b := column(footprint.end.x, footprint.end.y)
			var bounds := Rect2i(a, b - a + Vector2i.ONE).intersection(area)
			for z in range(bounds.position.y, bounds.end.y):
				for x in range(bounds.position.x, bounds.end.x):
					for k in LAYERS:
						var p := probe_centre(x, z, k, ground)
						var index := (k * CELLS + z) * CELLS + x
						if visited.has(index) or not room.holds(p, true, OVER_ROOF):
							continue
						visited[index] = true
						var sky := 0.0
						for o: Dictionary in portals:
							var to: Vector3 = o.at - p
							var d := maxf(to.length(), 0.1)
							sky += o.area * maxf(to.dot(o.out) / d, 0.0) / (TAU * d * d)
						var px: PackedByteArray = result.layers[k]
						var offset := ((z - area.position.y) * area.size.x + x - area.position.x) * 4
						var visibility := clampf(sky, 0.0, 1.0)
						px[offset + 3] = mini(255, mini(px[offset + 3], roundi(visibility * 255.0)) + roundi(fill.a * 255.0))
						for channel in 3:
							px[offset + channel] = mini(255, roundi(px[offset + channel] * visibility + fill[channel] * ENCODE * 255.0))


## Split flux: the light a closed room's surfaces pass between them, the same everywhere in it. RGB is entering sunlight
## in the sun's irradiance, alpha sky light in the open sky's, each times reflectance / (1 - reflectance) over the
## room's surface area; reflectance is its pieces' mean colour, as bounce off them is taken.
static func interreflected(rooms: Array, colors: PackedColorArray, sun: Vector3) -> Color:
	var surface := 0.0
	var paint := Color(0, 0, 0)
	var painted := 0
	var sun_in := 0.0
	var sky_in := 0.0
	var day := clampf(sun.y * 4.0, 0.0, 1.0)
	for room: Lamps.Room in rooms:
		var middle := room.rect.get_center()
		var height := (room.top if is_finite(room.top) else room.roof.height_at(middle.x, middle.y)) - room.floor
		for polygon in room.inside:
			var span := 0.0
			var twice := 0.0
			for i in polygon.size():
				var next := polygon[(i + 1) % polygon.size()]
				span += polygon[i].distance_to(next)
				twice += polygon[i].cross(next)
			surface += absf(twice) + span * height
		var a := column(room.rect.position.x, room.rect.position.y)
		var b := column(room.rect.end.x, room.rect.end.y)
		for z in range(maxi(a.y, 0), mini(b.y + 1, CELLS)):
			for x in range(maxi(a.x, 0), mini(b.x + 1, CELLS)):
				var c := colors[z * CELLS + x]
				if c != Color(0, 0, 0):
					paint += c
					painted += 1
		for o: Dictionary in room.openings:
			sun_in += o.area * maxf((o.out as Vector3).dot(sun), 0.0) * day
			# A wall's opening sees half the sky, the upper half.
			sky_in += o.area * 0.5
	if surface <= 0.0 or painted == 0:
		return Color(0, 0, 0, 0)
	var albedo := paint / painted * ALBEDO
	var gain := Color(albedo.r / (1.0 - albedo.r), albedo.g / (1.0 - albedo.g), albedo.b / (1.0 - albedo.b))
	var sun_fill := gain * (sun_in / surface)
	return Color(sun_fill.r, sun_fill.g, sun_fill.b, gain.get_luminance() * sky_in / surface)


func _refill(c: Vector2i) -> void:
	var bottom := INF
	var top := -INF
	var sum := Color(0, 0, 0)
	var n := 0
	for o in _owners.values():
		if o.has(c):
			var v: Array = o[c]
			bottom = minf(bottom, v[0])
			top = maxf(top, v[1])
			sum += v[2]
			n += 1
	var i := c.y * CELLS + c.x
	_bottoms[i] = bottom
	_tops[i] = top
	_colors[i] = sum / n if n > 0 else Color(0, 0, 0)


static func grounds(heights: PackedFloat32Array) -> PackedFloat32Array:
	var g := PackedFloat32Array()
	g.resize(CELLS * CELLS)
	var v := Terrain.VERTS
	for j in CELLS:
		for i in CELLS:
			var at := j * v + i
			g[j * CELLS + i] = (heights[at] + heights[at + 1] + heights[at + v] + heights[at + v + 1]) * 0.25
	return g


## The probes over `area`: one RGBA8 byte array per layer.
static func solve(bottoms: PackedFloat32Array, tops: PackedFloat32Array, colors: PackedColorArray, ground: PackedFloat32Array, sun: Vector3, area: Rect2i) -> Dictionary:
	var sun_flat := Vector2(sun.x, sun.z)
	var sun_rise := sun.y / maxf(sun_flat.length(), 0.05)
	sun_flat = sun_flat.normalized() if sun_flat.length() > 0.0 else Vector2.ZERO
	var dirs: Array[Vector2i] = []
	var steps := PackedFloat32Array()
	var facing := PackedFloat32Array()
	for a in AZIMUTHS:
		var d := Vector2.from_angle(TAU * a / AZIMUTHS)
		dirs.append(Vector2i(roundi(d.x), roundi(d.y)))
		steps.append(Vector2(dirs[a]).length() * Terrain.STEP)
		facing.append(maxf(-Vector2(dirs[a]).normalized().dot(sun_flat), 0.0) * clampf(sun.y * 4.0, 0.0, 1.0))
	var lit := _lit(bottoms, tops, sun_flat, sun_rise, area)
	var hidden := PackedVector2Array()
	var layers := []
	for k in LAYERS:
		var px := PackedByteArray()
		px.resize(area.size.x * area.size.y * 4)
		layers.append(px)
	for j in area.size.y:
		for i in area.size.x:
			var c := area.position + Vector2i(i, j)
			var base := ground[c.y * CELLS + c.x]
			# Per direction, each built column passed: how far its middle is, its bottom and top and where it is.
			# The probe's own column comes first: a roof over it hides the sky above.
			var own := c.y * CELLS + c.x
			var near := []
			var found := tops[own] > -INF
			var overhead := found and bottoms[own] > base + HANGING
			for a in AZIMUTHS:
				var hits := []
				if overhead:
					hits.append([0.0, bottoms[own], tops[own], own])
				var p := c
				for s in REACH:
					p += dirs[a]
					if not AREA.has_point(p):
						break
					var at := p.y * CELLS + p.x
					if tops[at] > -INF:
						hits.append([steps[a] * (s + 1), bottoms[at], tops[at], at])
						found = true
				near.append(hits)
			var o := (j * area.size.x + i) * 4
			for k in LAYERS:
				var px: PackedByteArray = layers[k]
				if not found:
					px[o] = 0
					px[o + 1] = 0
					px[o + 2] = 0
					px[o + 3] = 255
					continue
				var h := base + k + 0.5
				var sky := 0.0
				var bounce := Color(0, 0, 0)
				for a in AZIMUTHS:
					# Hidden from the horizon up to sin_max, and in `hidden` the bands of sine of elevation above it
					# hidden by builds whose bottom is above the probe; a nearer column hides what lies behind it.
					var sin_max := 0.0
					var floating := false
					for hit: Array in near[a]:
						var rise: float = hit[2] - h
						var under: float = hit[1] - h
						if rise <= 0.0 or (hit[3] == own and under <= 0.0):
							continue
						var d: float = hit[0]
						var low := 0.0
						if under > 0.0:
							# What hangs over the probe is seen as its column's box, from the far foot to the near top,
							# so a roof's columns close up into one.
							var far := d + steps[a] * 0.5
							low = under / sqrt(under * under + far * far)
							d = maxf(d - steps[a] * 0.5, 0.0)
						var high: float = rise / sqrt(rise * rise + d * d)
						var seen := 0.0
						if low > sin_max:
							seen = _hide(hidden, Vector2(low, high))
							floating = true
						elif high > sin_max:
							seen = high - sin_max
							sin_max = high
							var m := 0
							while floating and m < hidden.size():
								var b := hidden[m]
								if b.x <= sin_max:
									seen -= maxf(minf(b.y, high) - b.x, 0.0)
									sin_max = maxf(sin_max, b.y)
									hidden.remove_at(m)
									m = 0
								else:
									m += 1
						# What hangs shows the probe only its shaded underside.
						if seen > 0.0 and under <= 0.0:
							bounce += colors[hit[3]] * (seen * facing[a] * lit[hit[3]])
					var covered := sin_max
					if floating:
						for b in hidden:
							covered += b.y - b.x
						hidden.clear()
					sky += 1.0 - covered
				sky /= AZIMUTHS
				# Each direction's slice of the upper hemisphere, weighted toward the horizon it was seen at.
				bounce *= ALBEDO * ENCODE * 255.0 * 2.0 / AZIMUTHS
				px[o] = clampi(roundi(bounce.r), 0, 255)
				px[o + 1] = clampi(roundi(bounce.g), 0, 255)
				px[o + 2] = clampi(roundi(bounce.b), 0, 255)
				px[o + 3] = clampi(roundi(sky * 255.0), 0, 255)
	return {"area": area, "layers": layers}


## A byte a ground cell, 255 in full shadow: every column's and crown's shadow run out from the sun, soft over a cell.
static func shadows(bottoms: PackedFloat32Array, tops: PackedFloat32Array, ground: PackedFloat32Array, crowns: PackedVector4Array, sun: Vector3) -> PackedByteArray:
	var hard := PackedByteArray()
	hard.resize(CELLS * CELLS)
	var soft := PackedByteArray()
	soft.resize(CELLS * CELLS)
	if sun.y <= 0.0:
		return soft
	var flat := Vector2(sun.x, sun.z)
	var away := -flat.normalized() if flat.length() > 0.01 else Vector2.ZERO
	var rise := sun.y / maxf(flat.length(), 0.01)
	for at in CELLS * CELLS:
		if tops[at] == -INF:
			continue
		var from := Vector2(at % CELLS + 0.5, at / CELLS + 0.5)
		var run := 0.0
		while run <= SHADE_REACH:
			var q := Vector2i((from + away * run).floor())
			if not AREA.has_point(q):
				break
			var to := q.y * CELLS + q.x
			if tops[at] - rise * run * Terrain.STEP <= ground[to]:
				break
			if bottoms[at] - rise * run * Terrain.STEP <= ground[to] + HANGING:
				hard[to] = 255
			if away == Vector2.ZERO:
				break
			run += 0.7
	var along := sqrt(1.0 + 1.0 / (rise * rise))
	for crown in crowns:
		var run := crown.y / rise
		if run > SHADE_REACH:
			continue
		var middle := Vector2(crown.x, crown.z) + away * run
		var long := crown.w * minf(along, 3.0)
		var a := column(middle.x - long, middle.y - long).max(Vector2i.ZERO)
		var b := column(middle.x + long, middle.y + long).min(AREA.end - Vector2i.ONE)
		for j in range(a.y, b.y + 1):
			for i in range(a.x, b.x + 1):
				var out := column_centre(i, j) - middle
				if Vector2(out.dot(away) * crown.w / long, out.cross(away)).length() < crown.w:
					hard[j * CELLS + i] = 255
	for at in CELLS * CELLS:
		if hard[at] == 0:
			continue
		var i := at % CELLS
		var j := at / CELLS
		# Clear of the edge cells, which the bank beyond the grid reads.
		if i < 2 or j < 2 or i > CELLS - 3 or j > CELLS - 3:
			continue
		for k in SOFT.size():
			var to := at + (k / 3 - 1) * CELLS + k % 3 - 1
			soft[to] = mini(soft[to] + SOFT[k], 255)
	return soft


## Adds `band` to the disjoint `hidden` bands and returns how much of it was not hidden already.
static func _hide(hidden: PackedVector2Array, band: Vector2) -> float:
	var seen := band.y - band.x
	var merged := band
	var i := 0
	while i < hidden.size():
		var b := hidden[i]
		if b.y < merged.x or b.x > merged.y:
			i += 1
			continue
		seen -= minf(b.y, band.y) - maxf(b.x, band.x)
		merged = Vector2(minf(b.x, merged.x), maxf(b.y, merged.y))
		hidden.remove_at(i)
	hidden.append(merged)
	return maxf(seen, 0.0)


## Per built column a probe in `area` can see: 1 where the sun reaches its faces at their middle height, else 0.
static func _lit(bottoms: PackedFloat32Array, tops: PackedFloat32Array, sun_flat: Vector2, sun_rise: float, area: Rect2i) -> PackedFloat32Array:
	var lit := PackedFloat32Array()
	lit.resize(CELLS * CELLS)
	var reach := area.grow(REACH).intersection(AREA)
	for j in range(reach.position.y, reach.end.y):
		for i in range(reach.position.x, reach.end.x):
			var at := j * CELLS + i
			if tops[at] == -INF:
				continue
			var mid := (tops[at] + bottoms[at]) * 0.5
			lit[at] = 1.0
			for s in range(1, SUN_WALK + 1):
				var p := Vector2(i + 0.5, j + 0.5) + sun_flat * s
				var q := Vector2i(floori(p.x), floori(p.y))
				if not AREA.has_point(q):
					break
				var ray := mid + sun_rise * s * Terrain.STEP
				if tops[q.y * CELLS + q.x] > ray and bottoms[q.y * CELLS + q.x] < ray:
					lit[at] = 0.0
					break
	return lit
