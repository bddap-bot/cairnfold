extends "res://../tests/support/suite.gd"

const HouseLeaks = preload("res://../tests/support/house_leaks.gd")

var probes := 0
var cases := 0
var triangles := 0
var instances := 0


func _run() -> void:
	for finish_kind in WallLayout.Finish.values():
		for pitch in [0.0, 1.2, 4.0]:
			for curve in [-RoofLayout.CURVE, 0.0, RoofLayout.CURVE]:
				for thatch in [false] if pitch == 0.0 else [false, true]:
					for raised in [0.0, 1.5]:
						_case(finish_kind, pitch, curve, thatch, raised)
	for curve in [-RoofLayout.CURVE, 0.0, RoofLayout.CURVE]:
		for pitch in [0.0, 1.2, 4.0]:
			for thatch in [false] if pitch == 0.0 else [false, true]:
				_case(WallLayout.Finish.BARE, pitch, curve, thatch, 1.5, RoofLayout.Kind.CONE)
	for end in [WallLayout.GableEnd.BOARDS, WallLayout.GableEnd.STEPS]:
		for finish_kind in WallLayout.Finish.values():
			for curve in [-RoofLayout.CURVE, 0.0, RoofLayout.CURVE]:
				for thatch in [false, true]:
					_case(finish_kind, 1.2, curve, thatch, 1.5, RoofLayout.Kind.GABLE, end)
	for pitch in [0.6, 1.2, 2.0, 4.0]:
		for curve in [-RoofLayout.CURVE, 0.0, RoofLayout.CURVE]:
			for span in [3.0, 4.0, 4.5]:
				_coped(pitch, curve, span)
	print("tests: roof closure: %d cases, %d probes, %d leaks; %d instances, %d triangles" % [cases, probes, failures, instances, triangles])
	finish()


## Seen square on, a coped gable's apex shows stone or mortar, never the backing on its centre line.
func _coped(pitch: float, curve: float, span: float) -> void:
	var r := RoofLayout.new()
	r.pitch = pitch
	r.curve = curve
	var w := WallLayout.new()
	w.seed = 216519444
	w.points = WallLayout.rectangle(Vector3.ZERO, Vector3(5.0, 0, 0), span)
	w.closed = true
	w.height = 2.4
	w.cover = WallLayout.Cover.ROOF
	w.gable = r
	w.build(Terrain.flat)
	var kinds := Wall.kinds()
	Wall.pack_roof(w, r, kinds, Palette.plain())
	var packed := Wall.pack(w, kinds, Palette.plain())
	var mesh := TriangleMesh.new()
	assert(mesh.create_from_faces(HouseLeaks.instances(packed.stone, kinds[Wall.Part.STONE]) + HouseLeaks.instances(packed.mortar, kinds[Wall.Part.MORTAR])))
	var f := r.frame()
	var proud := 0.0
	for st in w.stones:
		if st.kind == "mortar" and st.y > w.height + WallLayout.CAP:
			for p in WallLayout.drawn_corners(st):
				proud = maxf(proud, p.y - r.height_at(p.x, p.z))
	check(proud < 0.03, "a coped gable's mortar, pitch=%.1f curve=%.2f span=%.1f, stands %.2f m through its roof" % [pitch, curve, span, proud])
	var bare := 0
	for end in [-1.0, 1.0]:
		var face: Vector3 = f.mid + f.along * end * r.ridge_length() * 0.5
		for i in range(-8, 9):
			var at: Vector3 = face + f.across * i * 0.025
			at.y = r.base + 0.01
			while at.y < r.height_at(at.x, at.z) - 0.1:
				var hit := mesh.intersect_ray(at + f.along * end, -f.along * end)
				if hit.is_empty() or (hit.position - at).dot(f.along * end) < 0.05:
					bare += 1
				at.y += 0.02
	check(bare == 0, "the apex of a coped gable, pitch=%.1f curve=%.2f span=%.1f, shows its backing at %d points" % [pitch, curve, span, bare])


func _case(finish_kind: WallLayout.Finish, pitch: float, curve: float, thatch: bool, raised: float, kind := RoofLayout.Kind.GABLE, end_style := WallLayout.GableEnd.WALL) -> void:
	cases += 1
	var r := RoofLayout.new()
	r.kind = kind
	r.radius = 2.25
	r.pitch = pitch
	r.curve = curve
	r.thatch = thatch
	var w := WallLayout.new()
	w.seed = 216519444
	w.points = WallLayout.circle(Vector3.ZERO, r.radius) if kind == RoofLayout.Kind.CONE else WallLayout.rectangle(Vector3.ZERO, Vector3(7.75, 0, 0), 4.5)
	w.closed = true
	w.finish = finish_kind
	w.height = 2.4
	w.rise = raised
	w.cover = WallLayout.Cover.DECK if r.flat() else WallLayout.Cover.ROOF
	w.gable_end = end_style
	w.gable = r
	w.build(Terrain.flat)
	var kinds := Wall.kinds()
	var roof := Wall.pack_roof(w, r, kinds, Palette.plain())
	var packed := Wall.pack(w, kinds, Palette.plain())
	var rendered := Wall.new(w.seed, null, Terrain.new())
	rendered.layout = w
	rendered.add_roof(r)
	rendered._take(packed)
	rendered._pack_roof(roof)
	rendered._face_roof(rendered.roof, w)
	var faces := PackedVector3Array()
	for part in [Wall.Part.STONE, Wall.Part.MORTAR, Wall.Part.TIMBER, Wall.Part.TILE]:
		faces.append_array(HouseLeaks.instances(rendered._parts[part], kinds[part]))
		instances += rendered._parts[part].size() / kinds[part].stride()
	for node: MeshInstance3D in [rendered._torching, rendered._ceiling]:
		if node.mesh != null:
			var centre := node.mesh.get_aabb().get_center()
			var reach := 0.0
			for v in node.mesh.get_faces():
				reach = maxf(reach, v.distance_to(centre))
			check(node.visibility_range_end > 0.0 and node.visibility_range_end >= kinds[Wall.Part.TIMBER].near + reach - 0.001, "closure end=%d finish=%d: %s draws at every distance or vanishes while part of it stands within the near distance" % [end_style, finish_kind, node.name])
	check(rendered._backing.visibility_range_end == 0.0, "closure end=%d finish=%d: a gable's backing shows from outside, so it draws at every distance" % [end_style, finish_kind])
	for node in [rendered._gables, rendered._torching, rendered._backing, rendered._coat, rendered._ceiling]:
		if node.mesh != null:
			faces.append_array(node.mesh.get_faces())
	triangles += faces.size() / 3
	if rendered._backing.mesh != null and kind == RoofLayout.Kind.GABLE:
		var arrays := rendered._backing.mesh.surface_get_arrays(0)
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var colours: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		var along: Vector3 = r.frame().along
		var askew := 0
		for i in normals.size():
			if colours[i].r > 0.5 and absf(normals[i].dot(along)) < 0.99:
				askew += 1
		check(askew == 0, "closure end=%d finish=%d pitch=%.1f curve=%.2f: %d gable backing normals not square to the gable" % [end_style, finish_kind, pitch, curve, askew])
	rendered.free()
	var mesh := TriangleMesh.new()
	assert(mesh.create_from_faces(faces))
	var leaks := 0
	var corners: Array[float] = []
	corners.assign(w.corners() if kind == RoofLayout.Kind.GABLE else [0.0])
	for side in corners.size():
		for i in range(1, 20):
			var start: float = corners[side]
			var end: float = corners[side + 1] if side + 1 < corners.size() else w.length()
			var f := w.frame_at(lerpf(start, end, i / 20.0))
			var outward: Vector3 = f.tangent.cross(Vector3.UP) * -w.inner_side()
			var heights: Array[float] = []
			for dy_i in range(1, 14, 2):
				heights.append(f.point.y + w.height + dy_i * 0.01)
			for below in [0.05, 0.1]:
				heights.append(r.height_at(f.point.x, f.point.z) - below)
			for height in heights:
				var target: Vector3 = Vector3(f.point.x, height, f.point.z)
				for slope_i in range(-32, 33, 8):
					var slope := slope_i * 0.025
					var dir: Vector3 = (outward + Vector3.UP * slope).normalized()
					var origin := target - dir * 0.8
					if origin.y >= r.height_at(origin.x, origin.z) - RoofLayout.TORCHING_DROP:
						continue
					probes += 1
					var hit := mesh.intersect_ray(origin, dir)
					var cavity := w.plastered() and end_style == WallLayout.GableEnd.WALL and not r.flat() and side % 2 == 1 and slope == 0.0 and height < r.base and not hit.is_empty() and origin.distance_to(hit.position) > origin.distance_to(target)
					if hit.is_empty() or cavity:
						leaks += 1
						if leaks < 4:
							print("LEAK ", origin, " ", dir, " side ", side, " height ", height, " slope ", slope)
	failures += leaks
	if leaks > 0:
		print("FAIL: closure kind=%d end=%d finish=%d pitch=%.1f curve=%.2f thatch=%s raised=%.1f: %d leaks" % [kind, end_style, finish_kind, pitch, curve, thatch, raised, leaks])

