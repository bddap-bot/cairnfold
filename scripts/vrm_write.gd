extends GLTFDocumentExtension

## Writes a figure as VRM 1.0 from its root metas: "humanoid" ("spring_N" -> NodePath, a skeleton's bone as subname),
## "eyes" (from the head bone), "look" {type, ranges: per RANGES Vector2(max input degrees, output degrees)} and
## "springs" ({springs: [{joints, center, colliders, collide, grab}], colliders}, nodes as N of "spring_N", collide and
## grab as lists of "wearer" and "others"); bones are found by node name.

const BONES := ["hips", "spine", "chest", "upperChest", "neck", "head", "leftEye", "rightEye", "jaw", "leftUpperLeg", "leftLowerLeg", "leftFoot", "leftToes", "leftShoulder", "leftUpperArm", "leftLowerArm", "leftHand", "leftThumbMetacarpal", "leftThumbProximal", "leftThumbDistal", "leftIndexProximal", "leftIndexIntermediate", "leftIndexDistal", "leftMiddleProximal", "leftMiddleIntermediate", "leftMiddleDistal", "leftRingProximal", "leftRingIntermediate", "leftRingDistal", "leftLittleProximal", "leftLittleIntermediate", "leftLittleDistal", "rightUpperLeg", "rightLowerLeg", "rightFoot", "rightToes", "rightShoulder", "rightUpperArm", "rightLowerArm", "rightHand", "rightThumbMetacarpal", "rightThumbProximal", "rightThumbDistal", "rightIndexProximal", "rightIndexIntermediate", "rightIndexDistal", "rightMiddleProximal", "rightMiddleIntermediate", "rightMiddleDistal", "rightRingProximal", "rightRingIntermediate", "rightRingDistal", "rightLittleProximal", "rightLittleIntermediate", "rightLittleDistal"]
const SPRINGS := "VRMC_springBone"
## The version the game's reader requires of its spring extension.
const SPRINGS_VERSION := 1
const RANGES := ["rangeMapHorizontalInner", "rangeMapHorizontalOuter", "rangeMapVerticalDown", "rangeMapVerticalUp"]


func _export_preflight(state: GLTFState, root: Node) -> Error:
	var springs := _spring_extension(root)
	state.set_additional_data(&"springs", springs)
	state.set_additional_data(&"eyes", root.get_meta("eyes"))
	state.set_additional_data(&"look", root.get_meta("look"))
	state.add_used_extension("VRMC_vrm", false)
	if not springs.is_empty():
		state.add_used_extension(SPRINGS, false)
	return OK


## A chain with a joint the humanoid gives no path is left out, as import leaves out one with a joint it cannot find.
static func _spring_extension(root: Node) -> Dictionary:
	var definition: Dictionary = root.get_meta("springs", {})
	var human: Dictionary = root.get_meta("humanoid", {})
	var named := func(n: int) -> String:
		var path: Variant = human.get("spring_%d" % n)
		if not path is NodePath:
			return ""
		return (path as NodePath).get_concatenated_subnames() if (path as NodePath).get_subname_count() > 0 else String(root.get_node(path).name)
	var colliders := []
	for c: Dictionary in definition.get("colliders", []):
		var collider := {"shape": {"capsule": {"offset": _floats(c.offset), "tail": _floats(c.tail), "radius": c.radius}} if c.offset != c.tail else {"sphere": {"offset": _floats(c.offset), "radius": c.radius}}}
		var node: String = named.call(c.node)
		if node != "":
			collider.node = node
		colliders.append(collider)
	var groups := []
	var springs := []
	for chain: Dictionary in definition.get("springs", []):
		var joints := []
		for j: Dictionary in chain.joints:
			var g: Vector3 = j.gravity
			joints.append({"node": named.call(j.node), "stiffness": j.stiffness, "dragForce": j.drag, "hitRadius": j.radius, "gravityPower": g.length(), "gravityDir": _floats(g.normalized() if g.length() > 0.0 else Vector3.DOWN)})
		if joints.any(func(j: Dictionary) -> bool: return j.node == ""):
			continue
		var spring := {"joints": joints, "extras": {"collide": chain.collide, "grab": chain.grab}}
		var center: String = named.call(chain.center)
		if center != "":
			spring.center = center
		if not (chain.colliders as Array).is_empty():
			spring.colliderGroups = [groups.size()]
			groups.append({"colliders": chain.colliders})
		springs.append(spring)
	if springs.is_empty() and colliders.is_empty():
		return {}
	return {"specVersion": "1.0", "springs": springs, "colliders": colliders, "colliderGroups": groups}


static func _floats(x: Vector3) -> Array:
	return [x.x, x.y, x.z]


func _export_post(state: GLTFState) -> Error:
	var bones := {}
	var nodes := state.get_nodes()
	for i in nodes.size():
		var name := nodes[i].resource_name
		if name in BONES:
			bones[name] = {"node": i}
	var eyes: Vector3 = state.get_additional_data(&"eyes")
	var look: Dictionary = state.get_additional_data(&"look")
	var look_at := {"offsetFromHeadBone": [eyes.x, eyes.y, eyes.z], "type": look.type}
	for i in RANGES.size():
		look_at[RANGES[i]] = {"inputMaxValue": look.ranges[i].x, "outputScale": look.ranges[i].y}
	var exts: Dictionary = state.json.get_or_add("extensions", {})
	exts["VRMC_vrm"] = {
		"specVersion": "1.0",
		"meta": {"name": state.get_scene_name(), "authors": [ProjectSettings.get_setting("application/config/name")], "licenseUrl": "https://vrm.dev/licenses/1.0/", "avatarPermission": "everyone", "commercialUsage": "corporation", "modification": "allowModificationRedistribution"},
		"humanoid": {"humanBones": bones},
		"lookAt": look_at,
		"expressions": {"preset": {}, "custom": {}},
	}
	var indices := {}
	for i in nodes.size():
		indices[nodes[i].resource_name] = i
	var springs: Dictionary = state.get_additional_data(&"springs")
	if not springs.is_empty():
		for chain: Dictionary in springs.springs:
			if chain.has("center"):
				chain.center = indices[chain.center]
			for joint: Dictionary in chain.joints:
				joint.node = indices[joint.node]
		for collider: Dictionary in springs.colliders:
			if collider.has("node"):
				collider.node = indices[collider.node]
		springs.extras = {"version": SPRINGS_VERSION}
		exts[SPRINGS] = springs
	return OK


static var _registered := false


## Skins bind every bone: an unbound bone reads back as a plain node, and a read skin keeps only weighted ones.
static func write(root: Node3D, path: String) -> void:
	if not _registered:
		GLTFDocument.register_gltf_document_extension(new())
		_registered = true
	var doc := GLTFDocument.new()
	doc.visibility_mode = GLTFDocument.VISIBILITY_MODE_INCLUDE_OPTIONAL
	doc.image_format = "Lossless WebP"
	var state := GLTFState.new()
	var worn := {}
	var full := {}
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		var skeleton := mi.get_node_or_null(mi.skeleton) as Skeleton3D
		if mi.skin != null and skeleton != null:
			worn[mi] = mi.skin
			if not full.has([mi.skin, skeleton]):
				full[[mi.skin, skeleton]] = _binding_every_bone(mi.skin, skeleton)
			mi.skin = full[[mi.skin, skeleton]]
	var err := doc.append_from_scene(root, state)
	var glb := doc.generate_buffer(state) if err == OK else PackedByteArray()
	for mi: MeshInstance3D in worn:
		mi.skin = worn[mi]
	assert(err == OK, "vrm: cannot export %s" % root.name)
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(_positional(glb))


static func _binding_every_bone(skin: Skin, skeleton: Skeleton3D) -> Skin:
	var bound := {}
	for i in skin.get_bind_count():
		bound[Meshes.bind_bone(skin, i, skeleton)] = true
	var full := skin.duplicate() as Skin
	for b in skeleton.get_bone_count():
		if not bound.has(b):
			full.add_bind(b, skeleton.get_bone_global_rest(b).affine_inverse())
			full.set_bind_name(full.get_bind_count() - 1, skeleton.get_bone_name(b))
	return full


## Morph normals are rederived from positions and tangents dropped: Godot writes them as unit vectors rather than
## their change, so its own would turn every normal of the mesh.
static func _positional(glb: PackedByteArray) -> PackedByteArray:
	var json_size := glb.decode_u32(12)
	var json: Dictionary = JSON.parse_string(glb.slice(20, 20 + json_size).get_string_from_utf8())
	var bin := glb.slice(28 + json_size, 28 + json_size + glb.decode_u32(20 + json_size))
	var views: Array = json.bufferViews
	var accessors: Array = json.accessors
	var data := views.map(func(v: Dictionary) -> PackedByteArray: return bin.slice(int(v.get("byteOffset", 0)), int(v.get("byteOffset", 0)) + int(v.byteLength)))
	for mesh: Dictionary in json.get("meshes", []):
		for primitive: Dictionary in mesh.primitives:
			var targets: Array = primitive.get("targets", [])
			for target: Dictionary in targets:
				for k: String in ["NORMAL", "TANGENT"]:
					if target.has(k):
						(accessors[int(target[k])] as Dictionary).erase("bufferView")
						target.erase(k)
			if targets.is_empty():
				continue
			var turns := _shape_normals(primitive, accessors, views, data)
			for t in targets.size():
				var vertices: PackedInt32Array = turns[t][0]
				if vertices.is_empty():
					continue
				var values: PackedVector3Array = turns[t][1]
				var indices := PackedByteArray()
				indices.resize(vertices.size() * 4)
				var floats := PackedByteArray()
				floats.resize(values.size() * 12)
				for k in vertices.size():
					indices.encode_u32(k * 4, vertices[k])
					for c in 3:
						floats.encode_float(k * 12 + c * 4, values[k][c])
				for bytes: PackedByteArray in [indices, floats]:
					views.append({"buffer": 0, "byteLength": bytes.size()})
					data.append(bytes)
				accessors.append({"componentType": 5126, "count": accessors[int(primitive.attributes.POSITION)].count, "type": "VEC3", "sparse": {"count": vertices.size(), "indices": {"bufferView": views.size() - 2, "componentType": 5125}, "values": {"bufferView": views.size() - 1}}})
				(targets[t] as Dictionary).NORMAL = accessors.size() - 1
	var refs := []
	for acc: Dictionary in accessors:
		refs.append([acc, "bufferView"])
		if acc.has("sparse"):
			refs.append([acc.sparse.indices, "bufferView"])
			refs.append([acc.sparse.values, "bufferView"])
	for image: Dictionary in json.get("images", []):
		refs.append([image, "bufferView"])
	var kept := {}
	for r: Array in refs:
		if (r[0] as Dictionary).has(r[1]):
			kept[int(r[0][r[1]])] = true
	var renumbered := {}
	var out_views := []
	var out_bin := PackedByteArray()
	for v in views.size():
		if not kept.has(v):
			continue
		renumbered[v] = out_views.size()
		var view: Dictionary = views[v].duplicate()
		view.byteOffset = out_bin.size()
		out_views.append(view)
		out_bin.append_array(data[v])
		out_bin.resize((out_bin.size() + 3) & ~3)
	for r: Array in refs:
		if (r[0] as Dictionary).has(r[1]):
			r[0][r[1]] = renumbered[int(r[0][r[1]])]
	json.bufferViews = out_views
	json.buffers = [{"byteLength": out_bin.size()}]
	return _glb(_whole(json), out_bin)


static func _glb(json: Dictionary, bin: PackedByteArray) -> PackedByteArray:
	var text := JSON.stringify(json, "", false, true).to_utf8_buffer()
	while text.size() % 4 != 0:
		text.append(0x20)
	var out := PackedByteArray()
	out.resize(28 + text.size())
	out.encode_u32(0, 0x46546C67)
	out.encode_u32(4, 2)
	out.encode_u32(12, text.size())
	out.encode_u32(16, 0x4E4F534A)
	for i in text.size():
		out[20 + i] = text[i]
	out.encode_u32(20 + text.size(), bin.size())
	out.encode_u32(24 + text.size(), 0x004E4942)
	out.append_array(bin)
	out.encode_u32(8, out.size())
	return out


## Per morph target, [the vertices whose normal it turns, ascending, each one's change], welded by position.
static func _shape_normals(primitive: Dictionary, accessors: Array, views: Array, data: Array) -> Array:
	var positions := _vec3s(accessors[int(primitive.attributes.POSITION)], views, data)
	var count := positions.size()
	var faces: PackedInt32Array
	if primitive.has("indices"):
		var acc: Dictionary = accessors[int(primitive.indices)]
		faces = _integers(acc, int(acc.count), data)
	else:
		faces = PackedInt32Array(range(count))
	var welded := PackedInt32Array()
	welded.resize(count)
	var first := {}
	for i in count:
		welded[i] = first.get_or_add(positions[i], i)
	var base := PackedVector3Array()
	base.resize(count)
	for f in range(0, faces.size(), 3):
		var n := _face(positions, faces, f)
		for c in 3:
			base[welded[faces[f + c]]] += n
	var corners := PackedInt32Array()
	corners.resize(faces.size())
	for k in faces.size():
		corners[k] = k - k % 3
	var around := _groups(count, faces, corners)
	var faces_at: PackedInt32Array = around[0]
	var faces_of: PackedInt32Array = around[1]
	var members := _groups(count, welded, PackedInt32Array(range(count)))
	var members_at: PackedInt32Array = members[0]
	var members_of: PackedInt32Array = members[1]
	var out := []
	for target: Dictionary in primitive.targets:
		var moves := _vec3s(accessors[int(target.POSITION)], views, data)
		var moved := positions.duplicate()
		var touched := {}
		for i in count:
			if moves[i] != Vector3.ZERO:
				moved[i] += moves[i]
				for k in range(faces_at[i], faces_at[i + 1]):
					touched[faces_of[k]] = true
		var sums := {}
		for f: int in touched:
			var change := _face(moved, faces, f) - _face(positions, faces, f)
			for c in 3:
				var w := welded[faces[f + c]]
				sums[w] = sums.get(w, base[w]) + change
		var vertices := PackedInt32Array()
		var values := PackedVector3Array()
		for w: int in sums:
			var turn: Vector3 = (sums[w] as Vector3).normalized() - base[w].normalized()
			if turn.length_squared() < 1e-12:
				continue
			for k in range(members_at[w], members_at[w + 1]):
				vertices.append(members_of[k])
				values.append(turn)
		var order := Array(range(vertices.size()))
		order.sort_custom(func(a: int, b: int) -> bool: return vertices[a] < vertices[b])
		out.append([PackedInt32Array(order.map(func(k: int) -> int: return vertices[k])), PackedVector3Array(order.map(func(k: int) -> Vector3: return values[k]))])
	return out


static func _face(positions: PackedVector3Array, faces: PackedInt32Array, f: int) -> Vector3:
	var a := positions[faces[f]]
	return (positions[faces[f + 1]] - a).cross(positions[faces[f + 2]] - a)


## [offsets, grouped]: key i's values are grouped[offsets[i]] to grouped[offsets[i + 1]], in their order in `values`;
## each key is below `count`.
static func _groups(count: int, keys: PackedInt32Array, values: PackedInt32Array) -> Array:
	var offsets := PackedInt32Array()
	offsets.resize(count + 1)
	for key in keys:
		offsets[key + 1] += 1
	for i in count:
		offsets[i + 1] += offsets[i]
	var grouped := PackedInt32Array()
	grouped.resize(keys.size())
	var next := offsets.duplicate()
	for k in keys.size():
		grouped[next[keys[k]]] = values[k]
		next[keys[k]] += 1
	return [offsets, grouped]


static func _vec3s(acc: Dictionary, views: Array, data: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(int(acc.count))
	if acc.has("bufferView"):
		var bytes: PackedByteArray = data[int(acc.bufferView)]
		var stride := int((views[int(acc.bufferView)] as Dictionary).get("byteStride", 12))
		var at := int(acc.get("byteOffset", 0))
		for i in out.size():
			out[i] = _vec3(bytes, at + i * stride)
	if acc.has("sparse"):
		var sparse: Dictionary = acc.sparse
		var indices := _integers(sparse.indices, int(sparse.count), data)
		var bytes: PackedByteArray = data[int(sparse.values.bufferView)]
		var at := int(sparse.values.get("byteOffset", 0))
		for k in indices.size():
			out[indices[k]] = _vec3(bytes, at + k * 12)
	return out


static func _vec3(bytes: PackedByteArray, at: int) -> Vector3:
	return Vector3(bytes.decode_float(at), bytes.decode_float(at + 4), bytes.decode_float(at + 8))


static func _integers(ref: Dictionary, count: int, data: Array) -> PackedInt32Array:
	var bytes: PackedByteArray = data[int(ref.bufferView)]
	var at := int(ref.get("byteOffset", 0))
	var out := PackedInt32Array()
	out.resize(count)
	match int(ref.componentType):
		5121:
			for i in count:
				out[i] = bytes.decode_u8(at + i)
		5123:
			for i in count:
				out[i] = bytes.decode_u16(at + i * 2)
		_:
			for i in count:
				out[i] = bytes.decode_u32(at + i * 4)
	return out


## JSON reads every number as a float; glTF writes indices and counts as integers.
static func _whole(v: Variant) -> Variant:
	if v is Dictionary:
		for k: String in v:
			v[k] = _whole(v[k])
	elif v is Array:
		for i in (v as Array).size():
			v[i] = _whole(v[i])
	elif v is float and v == floorf(v) and absf(v) < 1e15:
		return int(v)
	return v
