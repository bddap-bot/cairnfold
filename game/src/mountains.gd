class_name Mountains
extends RefCounted

## Folded fells round the meadow, each range paler than the one before it. Each dips where the sun rises and sets, so
## it comes up and goes down through a pass.

## radius: the ridge's distance from the centre, far enough that both eyes and every step see it as distant; depth: how
## far in front of the ridge the foot lies; low, high: the ridge's span; haze: how much the air hides it; folds: how many
## noise cells round the circle, each a shoulder or a saddle.
const RANGES := [
	{"radius": 560.0, "depth": 300.0, "low": 34.0, "high": 104.0, "columns": 240, "seed": 5, "haze": 0.3, "folds": 9.0},
	{"radius": 940.0, "depth": 420.0, "low": 90.0, "high": 215.0, "columns": 200, "seed": 23, "haze": 0.58, "folds": 8.0},
	{"radius": 1400.0, "depth": 560.0, "low": 170.0, "high": 390.0, "columns": 176, "seed": 11, "haze": 0.78, "folds": 7.0},
]
## The farthest range's highest, the scale its shader and the lake's read heights on.
const TOP: float = RANGES[-1].high
## Rows from foot to ridge, each its share of the way back: a slope hollow at its foot and rounded at its brow.
const ROWS := [0.0, 0.16, 0.32, 0.48, 0.64, 0.8, 0.92, 1.0]
## Under the meadow's edge, over the bank's foot, out past the first ridge; the ranges' feet stand SUNK under it, so
## it meets them on a contour.
const LAKE := 3.5
const SUNK := 12.0
const FOOT := LAKE - SUNK
## Metres between the lake's shore vertices.
const SHORE_STEP := 5.0
const LAKE_OUT := 600.0
const RIDGE_SAMPLES := 512
## The sun's elevation in degrees where a pass is centred on its path, rising and setting.
const PASS_SUN := 4.0
## How far either side of a pass's centre it opens, in radians, and how low it takes the ridge.
const PASS_WIDTH := 0.42
const PASS_DEPTH := 0.7
## How deep the gills between a slope's spurs cut into it, as a share of its height, and how many spurs a fold has.
const GILL := 0.3
const SPURS := 3.6


## Above the foot, at `azimuth` radians from +x toward +z.
static func ridge(r: Dictionary, noise: FastNoiseLite, azimuth: float) -> float:
	var on: Vector2 = Vector2(cos(azimuth), sin(azimuth)) * r.folds
	var h: float = lerpf(r.low, r.high, smoothstep(-0.55, 0.6, noise.get_noise_2dv(on)))
	return h * (1.0 - PASS_DEPTH * passes(azimuth))


static func hides(from: Vector3, dir: Vector3) -> bool:
	var flat := Vector2(dir.x, dir.z)
	if flat.length() < 1e-6:
		return false
	var rise := dir.y / flat.length()
	var start := Vector2(from.x, from.z)
	var way := flat.normalized()
	for r: Dictionary in RANGES:
		var along := _crossing(start, way, r.radius)
		if is_nan(along):
			continue
		var at := start + way * along
		if from.y + rise * along < FOOT + ridge(r, noise_for(r), at.angle()):
			return true
	return false


## The far crossing along the unit `way`, or NAN on a miss.
static func _crossing(p: Vector2, way: Vector2, radius: float) -> float:
	var b := p.dot(way)
	var d := b * b - p.length_squared() + radius * radius
	return -b + sqrt(d) if d >= 0.0 else NAN


## 1 in the middle of a pass toward the rising or setting sun, 0 away from both.
static func passes(azimuth: float) -> float:
	var out := 0.0
	for toward in [Daylight.toward_sun(Daylight.sun_at(PASS_SUN, true)), Daylight.toward_sun(Daylight.sun_at(PASS_SUN, false))]:
		var off: float = absf(angle_difference(azimuth, atan2(toward.z, toward.x)))
		out = maxf(out, smoothstep(PASS_WIDTH, 0.0, off))
	return out


static func noise_for(r: Dictionary) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = r.seed
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = 0.16
	n.fractal_octaves = 3
	n.fractal_gain = 0.36
	return n


## Lake bed, then the ranges: COLOR.r the height in shares of TOP, .g the haze in front.
static func arrays() -> Array:
	var verts := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	_edge(verts, colors, indices)
	for r: Dictionary in RANGES:
		_range(verts, colors, indices, r)
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	for f in range(0, indices.size(), 3):
		var a := verts[indices[f]]
		var area := (verts[indices[f + 2]] - a).cross(verts[indices[f + 1]] - a)
		for k in 3:
			normals[indices[f + k]] += area
	for i in normals.size():
		normals[i] = normals[i].normalized()
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_COLOR] = colors
	out[Mesh.ARRAY_INDEX] = indices
	return out


static func _range(verts: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array, r: Dictionary) -> void:
	var noise := noise_for(r)
	var first := verts.size()
	var n: int = r.columns
	for row in ROWS.size():
		var t: float = ROWS[row]
		var climb := lerpf(t * t, smoothstep(0.0, 1.0, t), 0.6)
		for c in n:
			var a := TAU * c / n
			var on: Vector2 = Vector2(cos(a), sin(a)) * r.folds * SPURS
			# Gills wander as they climb and close under the brow, so the ridge stays the mirrored one.
			var gill := maxf(noise.get_noise_3d(on.x, on.y, 40.0 + t * 1.5), 0.0) * GILL * 4.0 * t * (1.0 - t)
			var h := ridge(r, noise, a) * climb * (1.0 - gill)
			var dist: float = r.radius - r.depth * (1.0 - t)
			verts.append(Vector3(cos(a) * dist, FOOT + h, sin(a) * dist))
			colors.append(Color(h / TOP, r.haze, 0.0))
	for row in ROWS.size() - 1:
		for c in n:
			var a := first + row * n + c
			var b := first + row * n + (c + 1) % n
			_quad(indices, a, b, a + n, b + n)


static func _quad(indices: PackedInt32Array, a: int, b: int, over_a: int, over_b: int) -> void:
	indices.append_array([a, over_a, b, b, over_a, over_b])


## Point for point from the bank's foot, so Terrain.bank_mesh meets it with no crack.
static func _edge(verts: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array) -> void:
	var r: Dictionary = RANGES[0]
	var bank := Terrain.edge(Terrain.BANK)
	var first := verts.size()
	for p in bank:
		var foot := Vector3(p.x, Terrain.BANK_FOOT, p.y)
		for v: Vector3 in [foot, _outward(foot, r.radius - r.depth, FOOT)]:
			verts.append(v)
			colors.append(Color(0.0, r.haze, 0.0))
	for k in bank.size():
		var a := first + k * 2
		var b := first + (k + 1) % bank.size() * 2
		_quad(indices, a, b, a + 1, b + 1)


static func _outward(p: Vector3, distance: float, y: float) -> Vector3:
	return Vector3(p.x, 0, p.z).normalized() * distance + Vector3.UP * y


static func lake_arrays() -> Array:
	var verts := PackedVector3Array()
	var shore := Terrain.edge(0.0)
	var every := int(SHORE_STEP / Terrain.STEP)
	for k in range(0, shore.size(), every):
		var a := Vector3(shore[k].x, LAKE, shore[k].y)
		var b := Vector3(shore[(k + every) % shore.size()].x, LAKE, shore[(k + every) % shore.size()].y)
		var fa := _outward(a, LAKE_OUT, LAKE)
		var fb := _outward(b, LAKE_OUT, LAKE)
		verts.append_array([a, b, fa, b, fb, fa])
	return Meshes.level(verts)


## R, G, B: each range's ridge over LAKE in shares of TOP, so the water mirrors the ranges without drawing them twice.
static func ridge_image() -> Image:
	var img := Image.create(RIDGE_SAMPLES, 1, false, Image.FORMAT_RGBF)
	var noises := RANGES.map(noise_for)
	for i in RIDGE_SAMPLES:
		var h := Color()
		for k in RANGES.size():
			h[k] = (FOOT - LAKE + ridge(RANGES[k], noises[k], TAU * i / RIDGE_SAMPLES)) / TOP
		img.set_pixel(i, 0, h)
	return img


## The ranges, and the lake's water.
static func build() -> Array[MeshInstance3D]:
	var material := ShaderMaterial.new()
	material.shader = preload("res://src/mountains.gdshader")
	var water := ShaderMaterial.new()
	water.shader = preload("res://src/lake.gdshader")
	water.set_shader_parameter("ridges", ImageTexture.create_from_image(ridge_image()))
	water.set_shader_parameter("level", LAKE)
	water.set_shader_parameter("radii", Vector3(RANGES[0].radius, RANGES[1].radius, RANGES[2].radius))
	water.set_shader_parameter("top", TOP)
	water.set_shader_parameter("haze", Vector3(RANGES[0].haze, RANGES[1].haze, RANGES[2].haze))
	return [_instance(arrays(), material), _instance(lake_arrays(), water)]


static func _instance(a: Array, material: ShaderMaterial) -> MeshInstance3D:
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	return mi
