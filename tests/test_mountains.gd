extends "res://../tests/support/suite.gd"

const GARDEN_CORNER := Terrain.SIZE * 0.5 * sqrt(2.0)
## Two eyes 64 mm apart see this far within a fortieth of a degree of each other: as far as the sky.
const STEREO_FAR := 140.0

var terrain := Terrain.new()


func _run() -> void:
	var a := Mountains.arrays()
	var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	_the_ranges_read_as_far_from_anywhere_in_the_garden(verts)
	_the_eye_and_the_sun_reach_past_them(verts)
	_every_face_faces_the_garden(verts, normals, indices)
	_slopes_shade_as_one_soft_fold(verts, normals, indices)
	_the_sun_rises_and_sets_through_a_pass()
	print("mountains: %d triangles, %d vertices" % [indices.size() / 3, verts.size()])
	_the_meadow_runs_down_into_the_lake(verts)
	_the_islet_stands_ahead_over_the_water()
	_the_ground_and_the_lake_bed_share_the_banks_foot(verts)
	_the_lake_reaches_past_the_first_ridge()
	_the_water_mirrors_the_ridges_as_they_stand()
	finish()


func _flat(p: Vector3) -> float:
	return Vector2(p.x, p.z).length()


func _the_ranges_read_as_far_from_anywhere_in_the_garden(verts: PackedVector3Array) -> void:
	var nearest := INF
	var bank_corner := (Terrain.SIZE * 0.5 + Terrain.BANK) * sqrt(2.0)
	for p in verts:
		if _flat(p) > bank_corner + 1.0:
			nearest = minf(nearest, _flat(p))
	check(nearest - GARDEN_CORNER > STEREO_FAR, "past the meadow, the ground stands %.0f m from the garden's corner" % (nearest - GARDEN_CORNER))


func _the_eye_and_the_sun_reach_past_them(verts: PackedVector3Array) -> void:
	var farthest := 0.0
	for p in verts:
		farthest = maxf(farthest, Vector3(_flat(p) + GARDEN_CORNER, p.y, 0).length())
	check(Look.DISC_DISTANCE > farthest, "the sun's disc stands in front of a ridge %.0f m off" % farthest)
	check(Rig.FAR > Look.DISC_DISTANCE * 1.05, "the eye's far clip cuts the sun's disc")


func _front(verts: PackedVector3Array, indices: PackedInt32Array, i: int) -> Vector3:
	return (verts[indices[i + 2]] - verts[indices[i]]).cross(verts[indices[i + 1]] - verts[indices[i]]).normalized()


func _every_face_faces_the_garden(verts: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array) -> void:
	var away := 0
	for i in range(0, indices.size(), 3):
		var front := _front(verts, indices, i)
		if front.dot(Vector3(0, 40, 0) - verts[indices[i]]) <= 0.0:
			away += 1
		for k in 3:
			if front.dot(normals[indices[i + k]]) <= 0.0:
				away += 1
	check(away == 0, "%d triangles or their corners' normals face away from the garden" % away)


func _slopes_shade_as_one_soft_fold(verts: PackedVector3Array, normals: PackedVector3Array, indices: PackedInt32Array) -> void:
	var corners := {}
	var points := 0
	for p in verts:
		if p.y > Mountains.FOOT + 0.01:
			points += 1
			corners[p] = true
	check(corners.size() == points, "%d vertices stand on %d points: a split one would draw a crease" % [points, corners.size()])
	var sharp := 0
	for i in range(0, indices.size(), 3):
		for k in 3:
			sharp += 1 if normals[indices[i + k]].dot(normals[indices[i + (k + 1) % 3]]) < 0.6 else 0
	check(sharp == 0, "along %d edges the shade turns more than 53°" % sharp)


func _the_sun_rises_and_sets_through_a_pass() -> void:
	var eye := Vector3(0, terrain.height_at(0, 0) + Look.STANDING, 0)
	var noises := Mountains.RANGES.map(Mountains.noise_for)
	for rising in [true, false]:
		var first := -1.0
		for i in 1001:
			var t := i / 1000.0 if rising else 1.0 - i / 1000.0
			var toward := Daylight.toward_sun(t)
			if toward.y <= 0.0:
				continue
			var az := atan2(toward.z, toward.x)
			var clear := true
			for k in Mountains.RANGES.size():
				var r: Dictionary = Mountains.RANGES[k]
				var top := Vector3(cos(az) * r.radius, Mountains.FOOT + Mountains.ridge(r, noises[k], az), sin(az) * r.radius)
				clear = clear and toward.y > (top - eye).normalized().y
			if clear:
				first = Daylight.elevation(t)
				break
		check(first > 0.0 and first < 8.0, "the sun first clears the ridges at %.1f° %s" % [first, "rising" if rising else "setting"])


func _the_meadow_runs_down_into_the_lake(verts: PackedVector3Array) -> void:
	var half := Terrain.SIZE * 0.5
	for p in Terrain.edge(0.0):
		check(terrain.height_at(p.x, p.y) > Terrain.LAKE, "the ground's edge lies under the lake at %s" % p)
	for azimuth: float in Terrain.SHORES:
		var out := Vector2.from_angle(azimuth)
		var edge := out * (half - 1.0) / maxf(absf(out.x), absf(out.y))
		check(terrain.height_at(edge.x, edge.y) < Terrain.LAKE + 2.0 and Terrain.BANK_FOOT < Terrain.LAKE, "the bank meets the water a step from the edge")
		var eye := Vector3(0, terrain.height_at(0, 0) + Look.STANDING, 0)
		var far := Vector3(out.x, 0.0, out.y) * 280.0 + Vector3.UP * Terrain.LAKE
		check(terrain.raycast(eye, (far - eye).normalized(), 100.0) == null, "standing in the middle one sees the water")
	var sunset := Daylight.toward_sun(Daylight.sun_at(Mountains.PASS_SUN, false))
	check(Terrain.shore_at(atan2(sunset.z, sunset.x)) > 0.9, "the sun sets over the water")
	for k in 72:
		var azimuth := TAU * k / 72
		var out := Vector2.from_angle(azimuth)
		if Terrain.shore_at(azimuth) == 0.0:
			var top := -INF
			for r in range(40, 78):
				top = maxf(top, terrain.height_at(out.x * r, out.y * r))
			check(top > Terrain.LAKE + 3.0, "hills stand before the lake elsewhere, %.1f m at %.0f°" % [top, rad_to_deg(azimuth)])
	var over := 0
	for p in verts:
		var out := maxf(absf(p.x), absf(p.z)) - half
		if out > 1.0 and out < Terrain.BANK + 1.0:
			over += 1 if p.y >= Terrain.LAKE else 0
	check(Mountains.FOOT < Terrain.LAKE, "the ranges' feet stand at %.1f m, over the lake" % Mountains.FOOT)
	check(over == 0, "%d points of the bank's foot stand out of the water" % over)


func _the_islet_stands_ahead_over_the_water() -> void:
	var at := Mountains.islet_at()
	check(Terrain.shore_at(atan2(at.z, at.x)) == 1.0, "a shore opens toward the islet")
	check(-at.z > absf(at.x), "ahead of the starting view, which looks down -z")
	var a := Mountains.islet_arrays()
	var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var inward := 0
	for i in range(0, indices.size(), 3):
		for k in 3:
			inward += 1 if _front(verts, indices, i).dot(normals[indices[i + k]]) <= 0.0 else 0
	check(inward == 0, "%d corners of the islet shade against their face" % inward)
	check(indices.size() / 3 < 700, "the islet takes %d triangles" % (indices.size() / 3))
	var nearest := INF
	for p in verts:
		nearest = minf(nearest, _flat(p))
	check(nearest - GARDEN_CORNER > STEREO_FAR - 15.0, "the islet stands %.0f m from the garden's corner" % (nearest - GARDEN_CORNER))


func _the_ground_and_the_lake_bed_share_the_banks_foot(verts: PackedVector3Array) -> void:
	var bed := {}
	for p in verts:
		bed[p] = true
	var ground: PackedVector3Array = Terrain.bank_mesh().surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var half := Terrain.SIZE * 0.5
	var feet := 0
	var missed := 0
	for p in ground:
		if maxf(absf(p.x), absf(p.z)) > half:
			feet += 1
			missed += 0 if bed.has(p) else 1
	check(feet == Terrain.edge(Terrain.BANK).size(), "the ground's bank has %d feet" % feet)
	check(missed == 0, "%d of the bank's feet are no point of the lake bed's edge" % missed)


func _the_lake_reaches_past_the_first_ridge() -> void:
	var water: PackedVector3Array = Mountains.lake_arrays()[Mesh.ARRAY_VERTEX]
	var reach := INF
	for p in water:
		check(is_equal_approx(p.y, Terrain.LAKE), "water at %.2f m, not the lake's %.2f m" % [p.y, Terrain.LAKE])
		if _flat(p) > Terrain.SIZE:
			reach = minf(reach, _flat(p))
	check(reach > Mountains.RANGES[0].radius, "the water stops %.0f m out, short of the first ridge" % reach)
	check(water.size() / 3 < 400, "the lake takes %d triangles" % (water.size() / 3))


func _the_water_mirrors_the_ridges_as_they_stand() -> void:
	var img := Mountains.ridge_image()
	var worst := 0.0
	for k in Mountains.RANGES.size():
		var r: Dictionary = Mountains.RANGES[k]
		var noise := Mountains.noise_for(r)
		for i in range(0, Mountains.RIDGE_SAMPLES, 7):
			var az := TAU * i / Mountains.RIDGE_SAMPLES
			var mirrored: float = img.get_pixel(i, 0)[k] * Mountains.TOP + Terrain.LAKE
			worst = maxf(worst, absf(mirrored - Mountains.FOOT - Mountains.ridge(r, noise, az)))
	check(worst < 0.05, "the mirrored ridge strays %.2f m from the ridge" % worst)
