extends SceneTree

## Writes game/avatars/*.vrm; run from game/ as
## godot4 --headless --path . --script ../scripts/avatars.gd
## Each a VRM 1.0 humanoid in T-pose facing +Z; surfaces whose material name starts with "tint" take the player's colour.

const VrmWrite = preload("res://../scripts/vrm_write.gd")

const WOOL := Color(0.90, 0.82, 0.70)
const DARK := Color(0.12, 0.1, 0.09)
const BARK := Color(0.42, 0.29, 0.17)
const BLUSH := Color(0.93, 0.62, 0.50)
## Degrees off ahead at which the eyes reach their full turn.
const LOOK_REACH := 30.0
## Radius and height of a gown's outline, collar to hem, standing in the T-pose.
const GOWN: Array[Vector2] = [Vector2(0.05, 1.475), Vector2(0.095, 1.455), Vector2(0.15, 1.405), Vector2(0.168, 1.33), Vector2(0.155, 1.2), Vector2(0.145, 1.08), Vector2(0.19, 0.93), Vector2(0.235, 0.7), Vector2(0.28, 0.42), Vector2(0.315, 0.2), Vector2(0.28, 0.2)]
## The same of a sleeve along the arm, shoulder to cuff, over how far out each ring stands.
const SLEEVE: Array[Vector2] = [Vector2(0.0, 0.1), Vector2(0.06, 0.12), Vector2(0.075, 0.18), Vector2(0.066, 0.3), Vector2(0.06, 0.45), Vector2(0.06, 0.56), Vector2(0.068, 0.64), Vector2(0.05, 0.64)]
## A figure is thinner front to back.
const DEPTH := 0.8


func _init() -> void:
	var folder: String = (Array(OS.get_cmdline_user_args()) + ["res://avatars"])[0]
	for a in [_pebble(), _acorn(), _hood()]:
		_tassel(a)
		var body := _skinned(a)
		a.free()
		VrmWrite.write(body, folder.path_join(body.name + ".vrm"))
		print("avatars: ", body.name)
		body.free()
	quit()


func _pebble() -> Node3D:
	var root := _skeleton("pebble")
	var head: Node3D = root.find_child("head", true, false)
	_part(head, _sphere(0.145, 16, 10), _mat(WOOL), Vector3(0, 0.12, -0.01), Vector3(1.05, 0.95, 0.88))
	_part(head, _lathe([Vector2(0.15, 0.17), Vector2(0.148, 0.21), Vector2(0.125, 0.262), Vector2(0.08, 0.298), Vector2(0.0, 0.31)], 16), _tint(), Vector3(0, 0, -0.022), Vector3(1, 1, 0.92))
	_part(head, _lathe([Vector2(0.14, 0.145), Vector2(0.165, 0.15), Vector2(0.165, 0.195), Vector2(0.14, 0.2)], 16), _mat(WOOL), Vector3(0, 0, -0.022), Vector3(1, 1, 0.92))
	_part(head, _sphere(0.042, 8, 5), _mat(WOOL), Vector3(0, 0.33, -0.022), Vector3.ONE)
	_eyes(root, DARK, Vector3(0.05, 0.1, 0.107), Vector3(0, 0.12, -0.05), Vector2(12, 8))
	_cheeks(head, _mat(BLUSH), Vector3(0.088, 0.065, 0.082))
	_neck(root)
	_mittens(root, _mat(WOOL))
	_gown(root, _tint(), _mat(WOOL))
	return root


func _acorn() -> Node3D:
	var root := _skeleton("acorn")
	var head: Node3D = root.find_child("head", true, false)
	_part(head, _sphere(0.13, 16, 10), _mat(WOOL), Vector3(0, 0.11, 0), Vector3(1, 1.1, 0.92))
	_part(head, _lathe([Vector2(0.12, 0.145), Vector2(0.155, 0.155), Vector2(0.162, 0.18), Vector2(0.14, 0.225), Vector2(0.09, 0.262), Vector2(0.02, 0.28), Vector2(0.013, 0.335), Vector2(0.0, 0.337)], 16), _mat(BARK), Vector3.ZERO, Vector3.ONE)
	_eyes(root, DARK, Vector3(0.048, 0.095, 0.103), Vector3(0, 0.11, 0), Vector2(20, 15))
	_cheeks(head, _mat(BLUSH), Vector3(0.078, 0.055, 0.085))
	_neck(root)
	_mittens(root, _mat(WOOL))
	_gown(root, _tint(), _mat(WOOL))
	return root


func _hood() -> Node3D:
	var root := _skeleton("hood")
	var head: Node3D = root.find_child("head", true, false)
	_part(head, _lathe([Vector2(0.0, 0.43), Vector2(0.03, 0.37), Vector2(0.085, 0.29), Vector2(0.132, 0.2), Vector2(0.15, 0.1), Vector2(0.135, 0.01), Vector2(0.15, -0.06), Vector2(0.2, -0.13), Vector2(0.17, -0.13)], 16), _tint(), Vector3(0, 0, -0.055), Vector3.ONE)
	_part(head, _sphere(0.118, 16, 8), _mat(WOOL), Vector3(0, 0.09, 0.02), Vector3(0.95, 1, 0.92))
	_eyes(root, DARK, Vector3(0.04, 0.095, 0.113), Vector3(0, 0.09, -0.03), Vector2(12, 8))
	_cheeks(head, _mat(BLUSH), Vector3(0.066, 0.055, 0.101))
	_mittens(root, _tint())
	_gown(root, _tint(), _mat(BARK))
	return root


## Parts on spring joints form a mesh of their own, bound to those joints alone, which the wearer sees (Rig.wear).
func _skinned(figure: Node3D) -> Node3D:
	var out := Node3D.new()
	out.name = figure.name
	for key in figure.get_meta_list():
		out.set_meta(key, figure.get_meta(key))
	var skeleton := Skeleton3D.new()
	skeleton.name = "skeleton"
	out.add_child(skeleton)
	var swaying := {}
	var human: Dictionary = figure.get_meta("humanoid")
	for chain: Dictionary in figure.get_meta("springs").springs:
		for joint: Dictionary in chain.joints:
			swaying[(human["spring_%d" % joint.node] as NodePath).get_concatenated_subnames()] = true
	var meshes := [{"binds": {}, "surfaces": {}}, {"binds": {}, "surfaces": {}}]
	_add_bones(figure, skeleton, -1, Transform3D.IDENTITY, swaying, meshes)
	skeleton.reset_bone_poses()
	for soft: Array in figure.get_meta("soft"):
		_join(meshes[0], soft[1], _bent(soft[0], soft[2], skeleton, meshes[0].binds))
	# Every bone is a joint of the body's skin, so that a glTF reader makes each one a bone of the skeleton.
	for bone in skeleton.get_bone_count():
		meshes[0].binds.get_or_add(bone, meshes[0].binds.size())
	for k in meshes.size():
		var m: Dictionary = meshes[k]
		if m.surfaces.is_empty():
			continue
		var mesh := ArrayMesh.new()
		for key: Array in m.surfaces:
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m.surfaces[key][1])
			mesh.surface_set_material(mesh.get_surface_count() - 1, m.surfaces[key][0])
		var skin := Skin.new()
		for bone: int in m.binds:
			skin.add_named_bind(skeleton.get_bone_name(bone), skeleton.get_bone_global_rest(bone).affine_inverse())
		var mi := MeshInstance3D.new()
		mi.name = ["body", "sway"][k]
		mi.mesh = mesh
		mi.skin = skin
		skeleton.add_child(mi)
		mi.skeleton = mi.get_path_to(skeleton)
	return out


func _add_bones(node: Node3D, skeleton: Skeleton3D, parent: int, at: Transform3D, swaying: Dictionary, meshes: Array) -> void:
	for c: Node3D in node.get_children():
		if c is MeshInstance3D:
			var m: Dictionary = meshes[1 if swaying.has(skeleton.get_bone_name(parent)) else 0]
			var bind: int = m.binds.get_or_add(parent, m.binds.size())
			var mat: StandardMaterial3D = (c as MeshInstance3D).mesh.surface_get_material(0)
			_join(m, mat, _placed((c as MeshInstance3D).mesh.surface_get_arrays(0), at * c.transform, bind))
			continue
		var bone := skeleton.add_bone(c.name)
		skeleton.set_bone_parent(bone, parent)
		skeleton.set_bone_rest(bone, c.transform)
		_add_bones(c, skeleton, bone, at * c.transform, swaying, meshes)


func _join(into: Dictionary, mat: StandardMaterial3D, part: Array) -> void:
	var surface: Array = into.surfaces.get_or_add([mat.resource_name, mat.albedo_color], [mat, []])
	if surface[1].is_empty():
		surface[1] = part
	else:
		Meshes.join(surface[1], part)


## `mesh`, standing in the figure's own frame, each vertex bound by `weigh` of where it stands: [bone, share] up to 4
## times.
func _bent(mesh: Mesh, weigh: Callable, skeleton: Skeleton3D, binds: Dictionary) -> Array:
	var out := _placed(mesh.surface_get_arrays(0), Transform3D.IDENTITY, 0)
	var vertex: PackedVector3Array = out[Mesh.ARRAY_VERTEX]
	for v in vertex.size():
		var shares: Array = weigh.call(vertex[v])
		var held := _held(shares.map(func(s: Array) -> float: return s[1]))
		for k in shares.size():
			if held[k] > 0:
				out[Mesh.ARRAY_BONES][v * 4 + k] = binds.get_or_add(skeleton.find_bone(shares[k][0]), binds.size())
			out[Mesh.ARRAY_WEIGHTS][v * 4 + k] = held[k] / STEPS
	return out


## A mesh holds a weight in so many steps, cut down to one: a built-in is held to its file to the bit
## (tests/test_avatar.gd, BEND_TOLERANCE).
const STEPS := 65535.0


## `shares` as steps that add up to all of them and that a mesh holds as the file says them, to the bit.
static func _held(shares: Array) -> PackedInt32Array:
	var whole := func(n: int) -> bool: return PackedFloat32Array([n / STEPS])[0] * STEPS >= n
	var out := PackedInt32Array()
	for s: float in shares:
		var n := roundi(s * STEPS)
		while not whole.call(n):
			n -= 1
		out.append(n)
	var most := shares.find(shares.max())
	var rest := shares.size() - 1 if most == 0 else 0
	while true:
		out[most] = int(STEPS)
		for k in out.size():
			out[most] -= out[k] if k != most else 0
		var sum := PackedFloat32Array([0.0])
		for n in out:
			sum[0] += PackedFloat32Array([n / STEPS])[0]
		if whole.call(out[most]) and sum[0] == 1.0:
			return out
		out[rest] += 1
		while not whole.call(out[rest]):
			out[rest] += 1
	return out


func _placed(arrays: Array, at: Transform3D, bind: int) -> Array:
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	var vertex := PackedVector3Array()
	var normal := PackedVector3Array()
	var turn := at.basis.inverse().transposed()
	for v: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
		vertex.append(at * v)
	for n: Vector3 in arrays[Mesh.ARRAY_NORMAL]:
		normal.append((turn * n).normalized())
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	for v in vertex.size():
		bones.append_array([bind, 0, 0, 0])
		weights.append_array([1.0, 0.0, 0.0, 0.0])
	out[Mesh.ARRAY_VERTEX] = vertex
	out[Mesh.ARRAY_NORMAL] = normal
	out[Mesh.ARRAY_INDEX] = arrays[Mesh.ARRAY_INDEX]
	out[Mesh.ARRAY_BONES] = bones
	out[Mesh.ARRAY_WEIGHTS] = weights
	return out


## Eyes 1.65 m up, as Rig.EYE.
func _skeleton(name: String) -> Node3D:
	var root := Node3D.new()
	root.name = name
	root.set_meta("eyes", Vector3(0, 0.12, 0.09))
	var hips := _bone(root, "hips", Vector3(0, 0.95, 0))
	var spine := _bone(hips, "spine", Vector3(0, 0.2, 0))
	_bone(spine, "head", Vector3(0, 0.38, 0))
	for side in [["left", 1.0], ["right", -1.0]]:
		var upper := _bone(spine, side[0] + "UpperArm", Vector3(0.18 * side[1], 0.25, 0))
		var lower := _bone(upper, side[0] + "LowerArm", Vector3(0.27 * side[1], 0, 0))
		_bone(lower, side[0] + "Hand", Vector3(0.25 * side[1], 0, 0))
		var thigh := _bone(hips, side[0] + "UpperLeg", Vector3(0.1 * side[1], -0.05, 0))
		var shin := _bone(thigh, side[0] + "LowerLeg", Vector3(0, -0.42, 0))
		_bone(shin, side[0] + "Foot", Vector3(0, -0.4, 0))
	return root


func _bone(parent: Node3D, name: String, at: Vector3) -> Node3D:
	var b := Node3D.new()
	b.name = name
	b.position = at
	parent.add_child(b)
	return b


## Eye bones sit behind the face, so a turned eye slides over it; `turn` caps it in degrees to stay on the face.
func _eyes(root: Node3D, colour: Color, at: Vector3, middle: Vector3, turn: Vector2) -> void:
	var across := Vector2(LOOK_REACH, turn.x)
	var upward := Vector2(LOOK_REACH, turn.y)
	root.set_meta("look", {"type": "bone", "ranges": [across, across, upward, upward]})
	var head: Node3D = root.find_child("head", true, false)
	for side in [["leftEye", 1.0], ["rightEye", -1.0]]:
		var eye := _bone(head, side[0], middle)
		_part(eye, _sphere(0.018, 6, 4), _mat(colour), at * Vector3(side[1], 1, 1) - middle, Vector3(1, 1.3, 0.9))


## Mittens lie along the arms, palms down, as VRM's T-pose holds hands.
func _mittens(root: Node3D, mat: Material) -> void:
	for side in [["leftHand", 1.0], ["rightHand", -1.0]]:
		var hand: Node3D = root.find_child(side[0], true, false)
		_part(hand, Meshes.rounded_box(0.45, 2, 5), mat, Vector3(0, -0.01, 0), Vector3(0.14, 0.06, 0.09))


## Bends with the head, which a body stands a little behind.
func _neck(root: Node3D) -> void:
	_soft(root, _lathe([Vector2(0.06, 1.43), Vector2(0.05, 1.5), Vector2(0.055, 1.6)], 10), _mat(WOOL), func(v: Vector3) -> Array:
		var up := smoothstep(1.45, 1.55, v.y)
		return [["head", up], ["spine", 1.0 - up]])


func _cheeks(head: Node3D, mat: Material, at: Vector3) -> void:
	for side in [1.0, -1.0]:
		_part(head, _sphere(0.02, 8, 4), mat, at * Vector3(side, 1, 1), Vector3(1, 0.8, 0.6))


## Hangs from the chest and sways on the legs, over a pair of boots, its collar, belt, cuffs and hem in `trim`.
func _gown(root: Node3D, mat: Material, trim: Material) -> void:
	var hip := _rest(root, "hips").y
	var chest := _rest(root, "spine").y
	var knee := _rest(root, "leftLowerLeg").y
	var hang := func(v: Vector3) -> Array:
		var left := smoothstep(-0.12, 0.12, v.x)
		if v.y >= hip:
			var up := smoothstep(hip, chest, v.y)
			return [["spine", up], ["hips", 1.0 - up]]
		if v.y > knee:
			var legs := smoothstep(hip, knee, v.y)
			return [["hips", 1.0 - legs], ["leftUpperLeg", legs * left], ["rightUpperLeg", legs * (1.0 - left)]]
		var shin := smoothstep(knee, knee - 0.23, v.y) * 0.5
		return [["leftUpperLeg", (1.0 - shin) * left], ["rightUpperLeg", (1.0 - shin) * (1.0 - left)], ["leftLowerLeg", shin * left], ["rightLowerLeg", shin * (1.0 - left)]]
	var deep := Transform3D(Basis.from_scale(Vector3(1, 1, DEPTH)))
	_soft(root, _lathe(GOWN, 18, deep), mat, hang)
	for band: Array in [[[Vector2(0.09, 1.44), Vector2(0.125, 1.445), Vector2(0.125, 1.485), Vector2(0.07, 1.49)], trim], [[Vector2(0.145, 1.05), Vector2(0.165, 1.055), Vector2(0.163, 1.1), Vector2(0.145, 1.105)], _mat(BARK)], [[Vector2(0.29, 0.19), Vector2(0.325, 0.2), Vector2(0.317, 0.25), Vector2(0.29, 0.255)], trim]]:
		_soft(root, _lathe(band[0], 18, deep), band[1], hang)
	for side in [["left", 1.0], ["right", -1.0]]:
		var elbow := _rest(root, side[0] + "LowerArm")
		var reach := func(v: Vector3) -> Array:
			var fore := smoothstep(-0.07, 0.07, absf(v.x) - absf(elbow.x))
			return [[side[0] + "LowerArm", fore], [side[0] + "UpperArm", 1.0 - fore]]
		var along := Transform3D(Basis(Vector3.BACK, -side[1] * PI * 0.5), Vector3.UP * elbow.y)
		_soft(root, _lathe(SLEEVE, 10, along), mat, reach)
		_soft(root, _lathe([Vector2(0.06, 0.6), Vector2(0.077, 0.605), Vector2(0.08, 0.645), Vector2(0.05, 0.65)], 10, along), trim, reach)
		_part(root.find_child(side[0] + "Foot", true, false), Meshes.rounded_box(0.45, 2, 5), _mat(BARK), Vector3(0, -0.03, 0.04), Vector3(0.1, 0.1, 0.2))


## Where a bone stands in the figure's own frame.
func _rest(root: Node3D, bone: String) -> Vector3:
	var at := Vector3.ZERO
	var n: Node3D = root.find_child(bone, true, false)
	while n != root:
		at += n.position
		n = n.get_parent()
	return at


func _soft(root: Node3D, mesh: Mesh, mat: Material, weigh: Callable) -> void:
	root.set_meta("soft", root.get_meta("soft", []) + [[mesh, mat, weigh]])


## `outline`, [radius, height] a ring, turned about the height, stood where `to` puts it.
func _lathe(outline: Array, segs: int, to := Transform3D.IDENTITY) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Vector2 in outline:
		for k in segs:
			st.add_vertex(to * Vector3(cos(k * TAU / segs) * p.x, p.y, sin(k * TAU / segs) * p.x))
	var rising: bool = outline[0].y < outline[-1].y
	for i in outline.size() - 1:
		for k in segs:
			var a := i * segs + k
			var b := i * segs + (k + 1) % segs
			for v: int in ([a, b, a + segs, b, b + segs, a + segs] if rising else [a, a + segs, b, b, a + segs, b + segs]):
				st.add_index(v)
	st.generate_normals()
	return st.commit()


func _part(bone: Node3D, mesh: Mesh, mat: Material, at: Vector3, size: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.name = "%s_%d" % [bone.name, bone.get_child_count()]
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(0))
	am.surface_set_material(0, mat)
	mi.mesh = am
	mi.position = at
	mi.scale = size
	bone.add_child(mi)


func _sphere(r: float, segs: int, rings: int) -> Mesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = segs
	m.rings = rings
	return m


func _cylinder(top: float, bottom: float, h: float, segs: int) -> Mesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.radial_segments = segs
	m.rings = 1
	return m


func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	return m


func _tint() -> StandardMaterial3D:
	var m := _mat(Color(0.8, 0.5, 0.35))
	m.resource_name = "tint"
	return m


func _tassel(root: Node3D) -> void:
	var nodes := ["tassel0", "tassel1", "tassel2", "tasselTip", "head"]
	var parent: Node3D = root.find_child("head", true, false)
	var joints := []
	for i in 3:
		parent = _bone(parent, nodes[i], Vector3(0.1, 0.12, -0.04) if i == 0 else Vector3(0, -0.09, 0))
		_part(parent, _cylinder(0.012, 0.016, 0.09, 5), _tint(), Vector3(0, -0.045, 0), Vector3.ONE)
		joints.append({"node": i, "stiffness": 0.35, "drag": 0.25, "radius": 0.015, "gravity": Vector3(0, -0.08, 0)})
	_bone(parent, nodes[3], Vector3(0, -0.09, 0))
	joints.append({"node": 3, "stiffness": 1.0, "drag": 0.5, "radius": 0.0, "gravity": Vector3.ZERO})
	var human := {}
	for i in nodes.size():
		human["spring_%d" % i] = NodePath("skeleton:" + nodes[i])
	root.set_meta("humanoid", human)
	var everyone := ["wearer", "others"]
	root.set_meta("springs", {"springs": [{"joints": joints, "center": -1, "colliders": [0], "collide": everyone, "grab": everyone}], "colliders": [{"node": nodes.find("head"), "offset": Vector3(0, 0.12, 0), "tail": Vector3(0, 0.12, 0), "radius": 0.145}]})
