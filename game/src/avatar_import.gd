class_name AvatarImport
extends GLTFDocumentExtension

## The bounds a player's file is read within, and how the game draws the glTF materials MToon does not, as Godot's glTF
## importer builds an avatar's scene (AvatarScene.pack). Files come from other players: a state carrying no `avatar_fits` is
## the game's own and passes untouched.

const PNG := [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]
static var _registered := false
static var _lock := Mutex.new()


## A state for AvatarScene.pack: `fits` answers an image's undecoded size, `image` may change each decoded one, `blends`
## answers how many vertices its blend shapes move in all.
static func state(fits: Callable, image: Callable, blends: Callable = func(_vertices: int) -> bool: return true) -> GLTFState:
	_lock.lock()
	if not _registered:
		# Ahead of Godot's own: skins compact before their meshes are converted, and images are measured before any
		# decoder of Godot's fills one.
		GLTFDocument.register_gltf_document_extension(AvatarImport.new(), true)
		GLTFDocument.register_gltf_document_extension(Images.new(), true)
		_registered = true
	_lock.unlock()
	var s := GLTFState.new()
	s.set_additional_data(&"avatar_fits", fits)
	s.set_additional_data(&"avatar_image", image)
	s.set_additional_data(&"avatar_blends", blends)
	s.set_additional_data(&"avatar_refused", "")
	s.set_additional_data(&"avatar_image_at", 0)
	s.set_additional_data(&"avatar_means", [])
	s.handle_binary_image = GLTFState.HANDLE_BINARY_EMBED_AS_UNCOMPRESSED
	s.create_animations = false
	return s


## Why the file read into `s` was refused, or "".
static func refused(s: GLTFState) -> String:
	return s.get_additional_data(&"avatar_refused")


## The images, ahead of Godot's decoders, so `fits` refuses an image from its header undecoded. Each one filled goes
## where AvatarScene's image keeper puts the images it builds textures from, which this may run ahead of. Means are
## taken here: reading a texture back from a worker thread waits on the main thread, forever if the game quits
## mid-read.
class Images extends GLTFDocumentExtension:
	func _parse_image_data(s: GLTFState, data: PackedByteArray, _mime: String, out: Image) -> Error:
		var fits: Variant = s.get_additional_data(&"avatar_fits")
		if not (fits is Callable and fits.is_valid()):
			return OK
		var kept: Variant = s.get_meta(Avatar.AvatarScene.KEPT, null)
		if kept is Array and not out in kept:
			(kept as Array).append(out)
		if s.get_additional_data(&"avatar_refused") != "":
			out.set_data(1, 1, false, Image.FORMAT_L8, PackedByteArray([0]))
			return OK
		var at: int = s.get_additional_data(&"avatar_image_at")
		s.set_additional_data(&"avatar_image_at", at + 1)
		var size := AvatarImport.image_size(data)
		var fit: bool = size.x > 0 and size.y > 0 and fits.call(size)
		if fit:
			Avatar.trace_import("decode")
			if data[0] == AvatarImport.PNG[0]:
				out.load_png_from_buffer(data)
			elif data[0] == 0xFF:
				out.load_jpg_from_buffer(data)
			else:
				out.load_webp_from_buffer(data)
		if out.is_empty():
			s.set_additional_data(&"avatar_refused", "image %d (%d bytes) %s" % [at, data.size(), "at %s is not the size its file measured" % size if size.x > 0 and size.y > 0 and not fit else "does not decode" if fit else "has no size this reads"])
			out.set_data(1, 1, false, Image.FORMAT_L8, PackedByteArray([0]))
			return OK
		(s.get_additional_data(&"avatar_image") as Callable).call(out)
		(s.get_additional_data(&"avatar_means") as Array).append(AvatarImport._mean(out))
		return OK


func _import_post_parse(s: GLTFState) -> Error:
	if not s.get_additional_data(&"avatar_fits") is Callable:
		return OK
	var blended := 0
	for gm in s.get_meshes():
		for i in gm.mesh.get_surface_count():
			blended += gm.mesh.get_blend_shape_count() * (gm.mesh.get_surface_arrays(i)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		if gm.mesh.get_surface_count() > RenderingServer.MAX_MESH_SURFACES:
			s.set_additional_data(&"avatar_refused", "a mesh of %d materials, past the %d one mesh draws" % [gm.mesh.get_surface_count(), RenderingServer.MAX_MESH_SURFACES])
	var images: Variant = s.json.get("images", [])
	var measured: int = s.get_additional_data(&"avatar_image_at")
	if images is Array and measured < (images as Array).size() and refused(s) == "":
		s.set_additional_data(&"avatar_refused", "image %d decoded where it was not measured" % measured)
	if refused(s) == "" and not (s.get_additional_data(&"avatar_blends") as Callable).call(blended):
		s.set_additional_data(&"avatar_refused", "blend shapes over %d vertices, past what the memory holds" % blended)
	for m in s.get_materials():
		if m is BaseMaterial3D:
			_in_garden(m)
	return OK


## An unreferenced or duplicate bind still costs a transform upload each frame.
func _import_post(s: GLTFState, root: Node) -> Error:
	var compacted := {}
	# Godot replaces colons when importing a morph. The evaluator binds by its glTF name.
	var names := {}
	var meshes: Array = s.get_meshes() if s.get_additional_data(&"avatar_fits") is Callable else []
	for i in meshes.size():
		var extras: Variant = s.json.meshes[i].get("extras")
		if not extras is Dictionary:
			continue
		var targets: Variant = extras.get("targetNames")
		if targets is Array and not targets.is_empty():
			names[meshes[i].mesh] = targets
	for mi: ImporterMeshInstance3D in root.find_children("*", "ImporterMeshInstance3D", true, false):
		if mi.mesh == null:
			continue
		var targets: Array = names.get(mi.mesh, [])
		if mi.skin != null:
			var key := [mi.mesh, mi.skin]
			if not compacted.has(key):
				compacted[key] = compact(mi.mesh, mi.skin)
			mi.mesh = compacted[key][0]
			mi.skin = compacted[key][1]
		for i in mini(targets.size(), mi.mesh.get_blend_shape_count()):
			if targets[i] is String and targets[i].contains(":"):
				mi.mesh.get_mesh().set_blend_shape_name(i, targets[i])
	return OK


static func compact(mesh: ImporterMesh, skin: Skin) -> Array:
	var used := {}
	for i in mesh.get_surface_count():
		var arrays := mesh.get_surface_arrays(i)
		if arrays[Mesh.ARRAY_BONES] == null:
			continue
		var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		for j in bones.size():
			if weights[j] > 0.0:
				used[bones[j]] = true
	if used.is_empty() or used.keys().min() < 0 or used.keys().max() >= skin.get_bind_count():
		return [mesh, skin]
	var indices := PackedInt32Array()
	indices.resize(skin.get_bind_count())
	var bindings := {}
	var kept := Skin.new()
	for i in skin.get_bind_count():
		if not used.has(i):
			continue
		var key := [skin.get_bind_bone(i), skin.get_bind_name(i), skin.get_bind_pose(i)]
		if not bindings.has(key):
			kept.add_bind(key[0], key[2])
			kept.set_bind_name(kept.get_bind_count() - 1, key[1])
			bindings[key] = kept.get_bind_count() - 1
		indices[i] = bindings[key]
	if kept.get_bind_count() == skin.get_bind_count():
		return [mesh, skin]
	var out := Meshes.shaped_like(mesh)
	for i in mesh.get_surface_count():
		var arrays := mesh.get_surface_arrays(i).duplicate()
		if arrays[Mesh.ARRAY_BONES] != null:
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			for j in bones.size():
				bones[j] = indices[bones[j]]
			arrays[Mesh.ARRAY_BONES] = bones
		var lods := {}
		for l in mesh.get_surface_lod_count(i):
			lods[mesh.get_surface_lod_size(i, l)] = mesh.get_surface_lod_indices(i, l)
		out.add_surface(mesh.get_surface_primitive_type(i), arrays, Meshes.surface_shapes(mesh, i), lods, mesh.get_surface_material(i), mesh.get_surface_name(i), mesh.get_surface_format(i) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	return [out, kept]


## A material MToon does not draw stands in the garden's light: an unlit surface would glow at night.
static func _in_garden(m: BaseMaterial3D) -> void:
	if m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		m.roughness = 1.0
		m.metallic = 0.0
	if m.transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS]:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
	elif m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR


## A file's cheaper way (Avatar.Way.plain): lit once a vertex, without normal maps or emission, which on a Quest 2 took
## 0.6, 0.39 and 0.21 ms off one avatar in view (docs/multiplayer.md, "Measurements").
static func plain(m: BaseMaterial3D) -> void:
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	m.normal_enabled = false
	m.normal_texture = null
	m.emission_enabled = false
	m.emission_texture = null


## Every image's size from its header, zero for one outside the file's own binary chunk.
static func images(glb: PackedByteArray) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if glb.size() < 28:
		return out
	var json_size := glb.decode_u32(12)
	var json: Variant = JSON.parse_string(glb.slice(20, 20 + json_size).get_string_from_utf8())
	if not json is Dictionary or not json.get("images") is Array or not json.get("bufferViews") is Array:
		return out
	var views: Array = json.bufferViews
	for image: Variant in json.images:
		var view: Variant = image.get("bufferView") if image is Dictionary else null
		var size := Vector2i.ZERO
		if (view is float or view is int) and view >= 0 and view < views.size() and views[int(view)] is Dictionary and _number(views[int(view)].get("buffer", 0.0), -1, 1, -1) == 0:
			var at := 28 + json_size + int(_number(views[int(view)].get("byteOffset", 0), 0, glb.size(), 0))
			size = image_size(glb.slice(at, at + int(_number(views[int(view)].get("byteLength", 0), 0, glb.size(), 0))))
		out.append(size)
	return out


static func _number(x: Variant, low: float, high: float, otherwise: float) -> float:
	return float(x) if (x is float or x is int) and x >= low and x <= high else otherwise


static func pixels(sizes: Array[Vector2i]) -> int:
	var out := 0
	for size in sizes:
		out += size.x * size.y
	return out


static func image_size(d: PackedByteArray) -> Vector2i:
	if d.size() >= 24 and Array(d.slice(0, 8)) == PNG and d.slice(12, 16).get_string_from_ascii() == "IHDR":
		return Vector2i(_u16(d, 16) << 16 | _u16(d, 18), _u16(d, 20) << 16 | _u16(d, 22))
	if d.size() >= 16 and d.slice(0, 4).get_string_from_ascii() == "RIFF" and d.slice(8, 12).get_string_from_ascii() == "WEBP":
		match d.slice(12, 16).get_string_from_ascii():
			"VP8L" when d.size() >= 25:
				var bits := d.decode_u32(21)
				return Vector2i((bits & 0x3FFF) + 1, ((bits >> 14) & 0x3FFF) + 1)
			"VP8X" when d.size() >= 31:
				return Vector2i((d.decode_u32(24) & 0xFFFFFF) + 1, (d.decode_u32(27) & 0xFFFFFF) + 1)
			"VP8 " when d.size() >= 30:
				return Vector2i(d.decode_u16(26) & 0x3FFF, d.decode_u16(28) & 0x3FFF)
		return Vector2i.ZERO
	if d.size() < 4 or d[0] != 0xFF or d[1] != 0xD8:
		return Vector2i.ZERO
	var i := 2
	while i + 8 < d.size() and d[i] == 0xFF:
		var marker := d[i + 1]
		if marker == 0xFF:
			i += 1
		elif marker == 0x01 or marker >= 0xD0 and marker <= 0xD7:
			i += 2
		elif marker >= 0xC0 and marker <= 0xCF and not marker in [0xC4, 0xC8, 0xCC]:
			return Vector2i(_u16(d, i + 7), _u16(d, i + 5))
		elif marker == 0xD9 or marker == 0xDA:
			break
		else:
			i += 2 + _u16(d, i + 2)
	return Vector2i.ZERO


static func _u16(d: PackedByteArray, at: int) -> int:
	return d[at] << 8 | d[at + 1]


## Each texel weighed by its alpha: a hair card's clear texels show nothing.
static func _mean(img: Image) -> Color:
	var m := img.duplicate() as Image
	m.clear_mipmaps()
	m.convert(Image.FORMAT_RGBA8)
	m.premultiply_alpha()
	m.generate_mipmaps()
	var c := Image.create_from_data(1, 1, false, Image.FORMAT_RGBA8, m.get_data().slice(m.get_mipmap_offset(m.get_mipmap_count()))).get_pixel(0, 0)
	return Color(c.r / c.a, c.g / c.a, c.b / c.a) if c.a > 0.0 else Color.WHITE


## The colour a stand-in body wears for the file read into `s`: its base colours weighed by the triangles they cover.
static func colour(s: GLTFState) -> Color:
	var means: Array = s.get_additional_data(&"avatar_means")
	var sum := Color(0, 0, 0, 0)
	for gm in s.get_meshes():
		for i in gm.mesh.get_surface_count():
			var arrays := gm.mesh.get_surface_arrays(i)
			var n: int = (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() if arrays[Mesh.ARRAY_INDEX] != null else (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			var m := gm.mesh.get_surface_material(i) as BaseMaterial3D
			var c := m.albedo_color.srgb_to_linear() if m else Color.WHITE
			var image := s.get_images().find(m.albedo_texture) if m and m.albedo_texture else -1
			if image >= 0 and image < means.size():
				c *= (means[image] as Color).srgb_to_linear()
			sum += Color(c.r * n, c.g * n, c.b * n, n)
	if sum.a <= 0.0:
		return Color.WHITE
	return Color(sum.r / sum.a, sum.g / sum.a, sum.b / sum.a).linear_to_srgb()
