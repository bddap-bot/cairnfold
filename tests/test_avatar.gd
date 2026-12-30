extends "res://../tests/support/suite.gd"

const AvatarScene = preload("res://addons/avatar_workshop/avatar_scene.gd")

## Provenance: tests/avatars/README.md.
const SAMPLES := ["crimsom-1.0.vrm", "crimsom-0.x.vrm", "godette-0.x.vrm", "twist-1.0.vrm"]
## Metres from the source's own skin a vertex may land, bent at elbows and knees.
## Box 2's measured maxima through the runtime this one replaced, to the micrometre: Godot holds bone weights at 16 bits,
## so a vertex far from its bones sits that much off however it is posed. The Unity-derived humanoid's was 0.045 mm.
const BEND_TOLERANCE := {"crimsom": 7.2e-5, "godette": 4.5e-5, "twist": 7.1e-5, "built-in": 0.0, "fixture": 4.5e-5}


func _run() -> void:
	for i in Avatar.BUILT_IN.size():
		_built_in_reads_as_humanoid(i)
		_headless_leaves_the_eyes_clear(Avatar.built_in(i), Avatar.BUILT_IN[i].get_file())
		_eye_bones_follow_the_look(Avatar.built_in(i), "built-in %d" % i)
	_pose_puts_the_eyes_on_the_head(Avatar.built_in(0), "pebble")
	for path in SAMPLES:
		var bytes := FileAccess.get_file_as_bytes(avatar_file(path))
		var worn := Avatar.read(bytes)
		check(worn != null, "%s reads as an avatar" % path)
		if worn != null:
			_within_limits(worn, path, Glb.json(bytes))
			_pose_puts_the_eyes_on_the_head(worn, path)
			_arms_join_shoulders_to_hands(worn, path)
			_fingers_curl_into_the_palm(worn, path)
			_joints_hold_their_size(path, Avatar.open(worn, Color.WHITE))
			_headless_leaves_the_eyes_clear(worn, path)
			await _skin_bends_as(worn, path, bytes, BEND_TOLERANCE[path.get_slice("-", 0)])
	for i in Avatar.BUILT_IN.size():
		await _skin_bends_as(Avatar.built_in(i), Avatar.BUILT_IN[i].get_file(), FileAccess.get_file_as_bytes(Avatar.BUILT_IN[i]), BEND_TOLERANCE["built-in"])
	var fixture := FileAccess.get_file_as_bytes(Avatar.FIXTURE)
	var model := Avatar.read(fixture)
	check(model != null, "the Avatar Workshop fixture reads as an avatar")
	if model != null:
		_pose_puts_the_eyes_on_the_head(model, "fixture")
		_arms_join_shoulders_to_hands(model, "fixture")
		await _skin_bends_as(model, "fixture", fixture, BEND_TOLERANCE["fixture"])
		_a_plain_way_draws_cheaper(model)
	_a_model_lacking_a_field_it_must_carry_is_refused_naming_it(fixture)
	_the_bespoke_fixture_takes_each_nearest_port()
	await _particles_draw_where_they_emit(fixture)
	_a_colour_averages_the_triangles_base_colours()
	_a_file_the_headset_does_not_draw_stands_in_a_built_in()
	_a_worker_thread_reads_a_file()
	_both_versions_stand_alike()
	_unweighted_children_keep_humanoid_bones()
	_a_mesh_of_more_surfaces_than_drawn_is_refused()
	_materials_stand_in_the_garden()
	_a_creators_fallback_travels_with_its_file()
	_blended_mtoon_mixes_in_linear_light()
	_read_skins_bind_only_weighed_bones()
	_hidden_avatars_pause()
	_a_plug_bends_into_another_avatars_socket()
	_a_folded_hand_reaches_the_skeleton()
	check(Avatar.read("not a vrm".to_utf8_buffer()) == null, "a file that is not glTF reads as nothing")
	_read_limits_follow_memory()
	_a_read_is_weighed_by_its_header()
	_unread_files_say_why()
	_images_are_measured_before_decoding()
	_textures_share_the_texel_limit()
	_textures_draw_at_their_shrink()
	_images_godot_would_decode_are_measured()
	_blend_shapes_are_bounded()
	finish()


func _a_colour_averages_the_triangles_base_colours() -> void:
	var blue := Color(0, 0, 1)
	var images: Array[Texture2D] = [ImageTexture.new(), ImageTexture.new()]
	var red := StandardMaterial3D.new()
	red.albedo_color = Color.RED
	var textured := StandardMaterial3D.new()
	textured.albedo_texture = images[1]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP, Vector3.ZERO, Vector3.RIGHT, Vector3.UP])
	var indexed := func(n: int) -> Array:
		var a := arrays.duplicate()
		a[Mesh.ARRAY_INDEX] = PackedInt32Array(range(n).map(func(i: int) -> int: return i % 3))
		return a
	var first := GLTFMesh.new()
	first.mesh = ImporterMesh.new()
	first.mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, indexed.call(300), [], {}, red)
	first.mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, indexed.call(100), [], {}, textured)
	var second := GLTFMesh.new()
	second.mesh = ImporterMesh.new()
	second.mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var state := AvatarImport.state(func(_s: Vector2i) -> bool: return true, func(_i: Image) -> void: pass)
	state.set_meshes([first, second])
	state.set_images(images)
	state.set_additional_data(&"avatar_means", [Color.WHITE, blue])
	var c := AvatarImport.colour(state)
	var want := (Color(306.0 / 406.0, 6.0 / 406.0, 106.0 / 406.0)).linear_to_srgb()
	check(c.is_equal_approx(want), "a model's colour is its triangles' base colours averaged: %s, want %s" % [c, want])
	check(AvatarImport.colour(AvatarImport.state(func(_s: Vector2i) -> bool: return true, func(_i: Image) -> void: pass)) == Color.WHITE, "a model with no meshes is white")
	var card := Image.create(2, 2, false, Image.FORMAT_RGBA8)
	card.fill(Color(0, 0, 0, 0))
	card.set_pixel(0, 0, Color(1, 0, 0, 1))
	var mean := AvatarImport._mean(card)
	check(mean.is_equal_approx(Color.RED) and not card.has_mipmaps(), "an image's mean weighs texels by alpha and leaves the image as it was: %s" % mean)
	var sample := Avatar.read(FileAccess.get_file_as_bytes(avatar_file("crimsom-1.0.vrm")))
	check(not sample.colour.is_equal_approx(Color.WHITE) and sample.colour.r > sample.colour.b, "a sample's colour reads from its images: %s" % sample.colour)


func _a_file_the_headset_does_not_draw_stands_in_a_built_in() -> void:
	var sample := Avatar.read(FileAccess.get_file_as_bytes(avatar_file("crimsom-1.0.vrm")))
	var whole := Avatar.drawn(sample, Color.RED, "file", Avatar.ways(sample, "file")[0], 1)
	check(whole.worn == sample and whole.tint == Color.RED and whole.source == "file", "a file the headset draws stands as itself")
	var stand_in := Avatar.drawn(sample, Color.RED, "file", null, 1)
	check(not whole.stand_in and stand_in.stand_in and stand_in.worn == Avatar.built_in(1) and stand_in.tint == sample.colour and stand_in.source == "file", "a file it does not draw stands as built-in 1 in the file's colour")
	var built_in := Avatar.drawn(Avatar.built_in(2), Color.RED, "", null, 1)
	check(built_in.worn == Avatar.built_in(2) and built_in.tint == Color.RED, "a built-in stands as itself whatever the headset draws")
	for a: Avatar in [whole, stand_in, built_in]:
		a.free()


func _a_worker_thread_reads_a_file() -> void:
	var thread := Thread.new()
	thread.start(Avatar.read.bind(FileAccess.get_file_as_bytes(avatar_file("godette-0.x.vrm"))))
	var worn: Avatar.Worn = thread.wait_to_finish()
	check(worn != null, "a file reads on a worker thread")
	if worn == null:
		return
	var a := Avatar.open(worn, Color.WHITE)
	root.add_child(a)
	a.stand()
	a.evaluate(0.0)
	check(a.find_children("*", "MeshInstance3D", true, false).size() > 0 and a.bone("hips").origin.y > 0.3, "and opens and stands on the main thread")
	a.free()


## A beacon makes every nearby Quest read the file it names, so images are refused from their headers.
func _images_are_measured_before_decoding() -> void:
	var bytes := FileAccess.get_file_as_bytes(avatar_file("crimsom-1.0.vrm"))
	var png := func(w: int, h: int) -> PackedByteArray: return Image.create_empty(w, h, false, Image.FORMAT_L8).save_png_to_buffer()
	var jpg := func(w: int, h: int) -> PackedByteArray: return Image.create_empty(w, h, false, Image.FORMAT_RGB8).save_jpg_to_buffer()
	var side := Avatar.MAX_IMAGE_SIDE
	check(Avatar.read(_with_images(bytes, [png.call(side, 1), jpg.call(1, side)])) != null, "images at the side limit are read")
	check(Avatar.read(_with_images(bytes, [png.call(side + 1, 1)])) == null, "a PNG wider than the limit is refused")
	check(Avatar.read(_with_images(bytes, [jpg.call(1, side + 1)])) == null, "a JPEG taller than the limit is refused")
	var wide_file := _with_images(bytes, [png.call(4097, 4096), png.call(4096, 4096)])
	var budget := Avatar.texture_budget()
	var needs := _to_read(wide_file, budget)
	check(Avatar.read(wide_file, needs - 1, budget) == null and Avatar._reading == 0, "a file decoding an image past a 4096 px square is refused, its hold released, where the memory available does not hold its read")
	check(Avatar.read(wide_file, needs, budget) != null and Avatar._reading == 0, "the same file is read where the memory available holds it, and its hold is released")
	Avatar._reading = 1
	check(Avatar.read(wide_file, needs, budget) == null, "memory a read under way holds is not counted available to a wide image")
	Avatar._reading = 0
	var cut: PackedByteArray = png.call(64, 64)
	check(Avatar.read(_with_images(bytes, [cut.slice(0, cut.size() - 20)])) == null, "an image that does not decode is refused, not handed to other decoders")
	check(Avatar.read(_with_images(bytes, [Image.create_empty(4, 4, false, Image.FORMAT_RGBA8).save_webp_to_buffer()])) != null, "a lossless WebP is read")
	check(Avatar.read(_with_images(bytes, [Image.create_empty(4, 4, false, Image.FORMAT_RGB8).save_webp_to_buffer(true)])) != null, "a lossy WebP is read")
	# cwebp -exact -lossless -z 9 of one clear pixel: a lossless WebP states its size within its first 25 bytes.
	var smallest := PackedByteArray([0x52, 0x49, 0x46, 0x46, 0x14, 0, 0, 0, 0x57, 0x45, 0x42, 0x50, 0x56, 0x50, 0x38, 0x4c, 0x08, 0, 0, 0, 0x2f, 0, 0, 0, 0x10, 0x88, 0x88, 0x08])
	check(AvatarImport.image_size(smallest) == Vector2i(1, 1) and Avatar.read(_with_images(bytes, [smallest])) != null, "a lossless WebP shorter than any other header is measured and read: %s" % AvatarImport.image_size(smallest))
	var measured := AvatarImport.header(_with_images(bytes, [png.call(64, 32), Image.create_empty(16, 8, false, Image.FORMAT_RGBA8).save_webp_to_buffer(), jpg.call(40, 20)])).images
	check(measured == [Vector2i(64, 32), Vector2i(16, 8), Vector2i(40, 20)] and AvatarImport.pixels(measured) == 64 * 32 + 16 * 8 + 40 * 20, "an avatar's images are measured from their headers: %s" % [measured])
	check(Avatar.read(_with_images(bytes, ["GIF89a".to_ascii_buffer() + cut])) == null, "an image that is neither PNG, JPEG nor WebP is refused")
	var many := []
	for i in Avatar.FLOOR_IMAGES:
		many.append(png.call(1, 1))
	check(Avatar.read(_with_images(bytes, many), 0) != null, "a file with as many images as the floor is read with no memory to spare")
	var more := _with_images(bytes, many + [png.call(1, 1), png.call(1, 1)])
	var holds := _to_read(more, budget)
	check(Avatar.read(more, holds - 1, budget) == null and Avatar._reading == 0, "a file with more images than the floor is refused where the memory available does not hold them")
	check(Avatar.read(more, holds, budget) != null and Avatar._reading == 0, "the same file is read where it does")
	var full: PackedByteArray = png.call(4096, 4096)
	check(Avatar.read(_with_images(bytes, Array(range(257)).map(func(_i: int) -> PackedByteArray: return full)), 1 << 40) == null, "blank images past the pixels a file may have decoded are refused with memory to spare, undecoded")
	check(Avatar.read(_with_images(bytes, Array(range(13)).map(func(_i: int) -> PackedByteArray: return full)), 0) != null, "13 images of a 4096 px square, 218 Mpx, are read with no memory to spare: a file's pixels bound its read by none")


func _read_limits_follow_memory() -> void:
	check(Avatar.max_bytes(0) == Avatar.FLOOR_BYTES and Avatar.max_bytes(800 << 20) == Avatar.FLOOR_BYTES, "a device with little memory reads at the floor")
	var longest_read := Avatar.max_bytes(8 << 30)
	var longest := AvatarImport.Header.new(PackedByteArray())
	longest.file_bytes = longest_read
	var longer := AvatarImport.Header.new(PackedByteArray())
	longer.file_bytes = longest_read + 2
	check(Avatar.needs(longest, 0) + Avatar.READ_LOW <= 8 << 30 and Avatar.needs(longer, 0) + Avatar.READ_LOW > 8 << 30, "past the floor, the longest file fetched is the longest any header lets the memory read: %d" % longest_read)
	var sample := FileAccess.get_file_as_bytes(avatar_file("crimsom-1.0.vrm"))
	check(Avatar.read(_padded(sample, Avatar.FLOOR_BYTES), 0) != null, "a file at the size floor is read with no memory to spare")
	var past := _padded(sample, Avatar.FLOOR_BYTES + 4)
	var budget := Avatar.texture_budget()
	var needs := _to_read(past, budget)
	check(Avatar.read(past, needs - 1, budget) == null and Avatar._reading == 0, "a file past the size floor is refused where the memory available does not hold its read")
	check(Avatar.read(past, needs, budget) != null and Avatar._reading == 0, "the same file is read where it does")
	var most := [0]
	var stages := []
	Avatar.on_import = func(stage: String) -> void:
		most[0] = maxi(most[0], Avatar._reading)
		stages.append(stage)
	Avatar.read(past, needs, budget)
	check(most[0] == needs - Avatar.READ_LOW, "a read under way holds what it needs: %d of %d" % [most[0], needs - Avatar.READ_LOW])
	stages.clear()
	Avatar.read(past, 0, budget)
	check(stages.is_empty(), "a file its length alone refuses is not parsed: %s" % [stages])
	Avatar.on_import = Callable()
	Avatar._reading = 1
	check(Avatar.read(past, needs, budget) == null, "memory a read under way holds is not counted available to another")
	Avatar._reading = 0


## Two reads of one size differ by what their headers name.
func _a_read_is_weighed_by_its_header() -> void:
	var bytes := FileAccess.get_file_as_bytes(avatar_file("crimsom-1.0.vrm"))
	var json := Glb.json(bytes)
	var header := AvatarImport.header(bytes)
	var vertices := 0
	var blended := 0
	for mesh: Dictionary in json.meshes:
		for prim: Dictionary in mesh.primitives:
			var count: int = json.accessors[int(prim.attributes.POSITION)].count
			vertices += count
			blended += count * (prim.get("targets", []) as Array).size()
	check(header.file_bytes == bytes.size() and header.json_bytes == bytes.decode_u32(12) and header.images.size() == json.images.size(), "a header holds its file's bytes, its JSON's and its images")
	check(vertices > 0 and blended > 0 and header.vertices == vertices and header.blended_vertices == blended, "and the vertices its meshes and blend shapes hold: %d, %d" % [header.vertices, header.blended_vertices])
	var least := Avatar.needs(AvatarImport.Header.new(PackedByteArray()), 0)
	var whole := 1 << 40
	for more: Array in [["file_bytes", 1 << 20], ["json_bytes", 1 << 20], ["vertices", 100000], ["blended_vertices", 100000], ["images", [Vector2i(64, 64)] as Array[Vector2i]]]:
		var h := AvatarImport.Header.new(PackedByteArray())
		h.set(more[0], more[1])
		check(Avatar.needs(h, whole) > least, "a header naming more %s needs more memory" % more[0])
	var h := AvatarImport.Header.new(PackedByteArray())
	h.images = [Vector2i(4096, 4096), Vector2i(4096, 4096)]
	var halved := Avatar.needs(h, whole) - Avatar.needs(h, 16 << 20)
	check(absf(halved - Avatar.READ_PER_TEXTURE_BYTE * Avatar.whole_textures(h.images) * 15 / 16) <= 2.0, "images shrunk to a quarter each way need a sixteenth of their textures: %d" % halved)
	var small := AvatarImport.Header.new(PackedByteArray())
	small.images = [Vector2i(2048, 4096), Vector2i(2048, 4096), Vector2i(2048, 4096), Vector2i(2048, 4096)]
	check(Avatar.needs(h, whole) - Avatar.needs(small, whole) > int(Avatar.READ_PER_WIDEST_PIXEL) << 22, "of as many pixels, the wider image needs more")
	small.images.resize(0)
	small.images.resize(300)
	check(Avatar.needs(small, whole) > least, "every image needs an allocation, however small")
	for floors: Array in [["json_bytes", Avatar.FLOOR_JSON_BYTES], ["vertices", Avatar.FLOOR_VERTICES], ["blended_vertices", Avatar.FLOOR_BLENDED_VERTICES]]:
		var at := AvatarImport.Header.new(PackedByteArray())
		at.set(floors[0], floors[1])
		var past := AvatarImport.Header.new(PackedByteArray())
		past.set(floors[0], floors[1] + 1)
		check(Avatar.within_floors(at, 0) and not Avatar.within_floors(past, 0), "every device reads a file up to its floor of %s, and no further" % floors[0])
	# Sizes a Vector2i holds as negative would cancel the other images' pixels.
	var png := Image.create_empty(1, 1, false, Image.FORMAT_L8).save_png_to_buffer()
	png[16] = 0x80
	png[19] = 0
	check(AvatarImport.image_size(png) == Vector2i.ZERO, "a PNG of a negative width has no size")
	# Two parts of one mesh share its corners and blend shapes, and Godot keeps of each only those its indices name.
	var shared := {"accessors": [{"count": 40, "bufferView": 0}, {"count": 3, "bufferView": 0, "type": "SCALAR"}, {"count": 60, "bufferView": 0, "type": "SCALAR"}, {"count": 40}],
		"bufferViews": [{"buffer": 0, "byteLength": 64}], "meshes": [{"primitives": [1, 2].map(func(i: int) -> Dictionary: return {"attributes": {"POSITION": 0}, "indices": i, "targets": [{"POSITION": 3}, {"POSITION": 0}]})}]}
	var room := PackedByteArray()
	room.resize(64)
	var parts := AvatarImport.header(Glb.pack(shared, room))
	check(parts.refused == "" and parts.blended_vertices == 2 * 3 + 2 * 40, "blend shapes shared by a mesh's parts weigh as no more vertices than each part has indices: %d" % parts.blended_vertices)
	var stored := Glb.pack(shared, room).size()
	check(parts.file_bytes == stored, "a blend shape's sparse accessor weighs as its vertices do")
	shared.accessors.append({"count": 7, "bufferView": -1})
	shared.skins = [{"inverseBindMatrices": 4}, {"inverseBindMatrices": 3}]
	shared.animations = [{"samplers": [{"input": 4, "output": 0}, {"input": 0, "output": 4}, 5]}]
	var unstored := Glb.pack(shared, room)
	check(AvatarImport.header(unstored).file_bytes == unstored.size() + 64 * (3 * 7 + 40), "an accessor with no bytes in the file weighs at each other use as the zeros made of it")
	for filler: int in [8, 2000]:
		var jpeg := PackedByteArray([0xFF, 0xD8])
		jpeg.resize(2 + filler)
		for i in filler:
			jpeg[2 + i] = 0xFF
		jpeg.append_array([0xFF, 0xC0, 0, 17, 8, 0, 5, 0, 6, 3])
		check(AvatarImport.image_size(jpeg) == (Vector2i(6, 5) if filler == 8 else Vector2i.ZERO), "a JPEG's size is read past %d bytes of filler only within a thousand segments" % filler)
	shared.accessors[3].count = 41
	check("more vertices than its surface" in AvatarImport.header(Glb.pack(shared, room)).refused, "a blend shape longer than its surface is refused")
	shared.accessors[3].count = 40
	for type: Variant in ["MAT4", 5]:
		shared.accessors[1].type = type
		check("not scalars" in AvatarImport.header(Glb.pack(shared, room)).refused, "indices of several numbers each would name more vertices than they count")
	json.accessors[int(json.meshes[0].primitives[0].indices)].count = 1 << 30
	var hollow := Glb.pack(json, Glb.bin(bytes))
	check(Avatar.read(hollow, 1 << 50) == null and "counts more" in AvatarImport.header(hollow).refused, "a file whose indices outnumber its bytes is refused whatever the memory")
	var indexed := AvatarImport.header(Glb.pack({"accessors": [{"count": 1}, {"count": 64, "type": "SCALAR"}], "meshes": [{"primitives": [{"attributes": {"POSITION": 0}, "indices": 1}]}]}, PackedByteArray([0, 0, 0, 0])))
	check(indexed.refused == "" and indexed.vertices == 4, "many indices over few vertices weigh as vertices do: %d" % indexed.vertices)
	for broken: Dictionary in [{"meshes": [{"primitives": [{"attributes": {"POSITION": -1}}]}], "accessors": [{"count": 1}]}, {"meshes": [null, {"primitives": [4, {}, {"attributes": {"POSITION": 9}}, {"attributes": {"POSITION": 0}, "targets": 1}]}], "accessors": [{"count": -5}], "images": [3, {"bufferView": -1}]}, {"meshes": [{"primitives": [{"attributes": {"POSITION": 0}}]}], "accessors": [{"count": 1e300}]}, {"meshes": [{"primitives": [{"attributes": {"POSITION": "0"}}]}], "accessors": [{"count": 1}]}]:
		var b := AvatarImport.header(Glb.pack(broken, PackedByteArray([0, 0, 0, 0])))
		check(b.refused != "" and b.vertices == 0 and b.blended_vertices == 0 and b.images.all(func(size: Vector2i) -> bool: return size == Vector2i.ZERO), "a header naming nonsense counts none of it")


## A file that is not read says what kept it, and only one weighed against the memory names a limit.
func _unread_files_say_why() -> void:
	var sample := FileAccess.get_file_as_bytes(avatar_file("crimsom-1.0.vrm"))
	check(Avatar.file_bytes(avatar_file("crimsom-1.0.vrm"), 0) == sample, "a file within the floors is read whole")
	var missing := ProjectSettings.globalize_path("user://no-such.vrm")
	var why := Avatar.unread(FileAccess.open(missing, FileAccess.READ), 0, 0)
	check(why.begins_with("it did not open") and not "memory" in why, "a file that does not open says so and names no limit: %s" % why)
	check(Avatar.file_bytes(missing).is_empty(), "a file that does not open gives no bytes")
	var empty := ProjectSettings.globalize_path("user://empty.vrm")
	FileAccess.open(empty, FileAccess.WRITE).close()
	why = Avatar.unread(FileAccess.open(empty, FileAccess.READ), 0, 0)
	check(why == "it is empty" and Avatar.file_bytes(empty).is_empty(), "an empty file says so and names no limit: %s" % why)
	var heavy := ProjectSettings.globalize_path("user://heavy.vrm")
	var f := FileAccess.open(heavy, FileAccess.WRITE)
	f.store_buffer(_padded(sample, Avatar.FLOOR_BYTES + 4))
	f.close()
	why = Avatar.unread(FileAccess.open(heavy, FileAccess.READ), Avatar.FLOOR_BYTES + 4, 0)
	check("the memory reads" in why and Avatar.file_bytes(heavy, 0).is_empty(), "a file past what the memory reads names that limit: %s" % why)
	check(Avatar.file_bytes(heavy, Avatar.READ_LOW + Avatar.READ_BASE + ceili(Avatar.READ_PER_BYTE * (Avatar.FLOOR_BYTES + 5))).size() == Avatar.FLOOR_BYTES + 4, "the same file's bytes are taken where the memory its length needs is available")
	DirAccess.remove_absolute(empty)
	DirAccess.remove_absolute(heavy)


## The least memory available that lets a file past the floors be read.
func _to_read(bytes: PackedByteArray, budget: int) -> int:
	return Avatar.needs(AvatarImport.header(bytes), budget) + Avatar.READ_LOW


func _padded(bytes: PackedByteArray, size: int) -> PackedByteArray:
	var json := Glb.json(bytes)
	var bin := Glb.bin(bytes)
	var out := Glb.pack(json, bin)
	while out.size() != size:
		bin.resize(bin.size() + size - out.size())
		json.buffers[0].byteLength = bin.size()
		out = Glb.pack(json, bin)
	return out


## The texture budget is set from the headers before any image decodes.
func _textures_share_the_texel_limit() -> void:
	var bytes := FileAccess.get_file_as_bytes(avatar_file("crimsom-1.0.vrm"))
	var png := func(w: int, h: int) -> PackedByteArray: return Image.create_empty(w, h, false, Image.FORMAT_RGBA8).save_png_to_buffer()
	var three := _with_images(bytes, [png.call(64, 64), png.call(64, 64), png.call(64, 64)])
	check(Avatar.read(three) != null, "a file whose images are all measured is read")
	var hidden := Glb.json(three)
	hidden.images[2] = {"uri": "data:image/png;base64," + Marshalls.raw_to_base64(png.call(4, 4)), "mimeType": "image/png"}
	check(Avatar.read(Glb.pack(hidden, Glb.bin(three))) == null, "a file holding an image its headers were not measured from is refused")
	var lying := Glb.json(three)
	lying.images.push_front({})
	check(Avatar.read(Glb.pack(lying, Glb.bin(three))) == null, "a file whose images decode out of the places they were measured in is refused")


## A texture budget shrinks the images a read decodes, and the scene draws those, not the file's, mipmapped.
func _textures_draw_at_their_shrink() -> void:
	var bytes := FileAccess.get_file_as_bytes(avatar_file("crimsom-1.0.vrm"))
	var model: AvatarModel = AvatarModel.read(bytes)
	var sizes := AvatarImport.header(bytes).images
	var state := AvatarImport.state(func(_s: Vector2i) -> bool: return true, func(img: Image) -> void: Avatar.scale_down(img, 4))
	var packed := AvatarImport.pack(model, state)
	var drawn: Array = (packed.textures as Array).map(func(t: Texture2D) -> Vector2i: return Vector2i(t.get_size()) if t else Vector2i.ZERO)
	var shrunk := sizes.map(func(s: Vector2i) -> Vector2i: return Vector2i(maxi(1, s.x / 4), maxi(1, s.y / 4)))
	check(not drawn.is_empty() and drawn.all(func(d: Vector2i) -> bool: return d in shrunk), "textures shrunk four times draw at a quarter of their file's size: %s of %s" % [drawn.slice(0, 3), sizes.slice(0, 3)])
	check((packed.textures as Array).all(func(t: Texture2D) -> bool: return t is ImageTexture and t.get_image().has_mipmaps()), "and mipmapped from the shrunk image")


## A KTX2 image of 4x4 texels (toktx --t2), which Godot decodes but the reader measures no size of.
const KTX2 := "q0tUWCAyMLsNChoKKwAAAAEAAAAEAAAABAAAAAAAAAAAAAAAAQAAAAEAAAAAAAAAaAAAAFwAAADEAAAAUAAAAAAAAAAAAAAAAAAAAAAAAAAUAQAAAAAAAEAAAAAAAAAAQAAAAAAAAABcAAAAAAAAAAIAWAABAQIAAAAAAAQAAAAAAAAAAAAHAAAAAAAAAAAA/wAAAAgABwEAAAAAAAAAAP8AAAAQAAcCAAAAAAAAAAD/AAAAGAAHHwAAAAAAAAAA/wAAABIAAABLVFhvcmllbnRhdGlvbgByZAAAADMAAABLVFh3cml0ZXIAdG9rdHggR0lULU5PVEZPVU5EIC8gbGlia3R4IEdJVC1OT1RGT1VORAAAyFAo/8hQKP/IUCj/yFAo/8hQKP/IUCj/yFAo/8hQKP/IUCj/yFAo/8hQKP/IUCj/yFAo/8hQKP/IUCj/yFAo/w=="


## Images labelled for the glTF texture extensions Godot decodes itself still pass the reader: measured, shrunk and
## mipmapped, or refused.
func _images_godot_would_decode_are_measured() -> void:
	var bytes := FileAccess.get_file_as_bytes(avatar_file("crimsom-1.0.vrm"))
	var square := Image.create_empty(64, 64, false, Image.FORMAT_RGBA8)
	square.fill(Color(0.8, 0.3, 0.2))
	var labelled := func(image: PackedByteArray, mime: String, extension: String) -> PackedByteArray:
		var file := _with_images(bytes, [image, image, image])
		var json := Glb.json(file)
		for im: Dictionary in json.images:
			im.mimeType = mime
		for t: Dictionary in json.textures:
			t.extensions = {extension: {"source": t.source}}
		json.extensionsUsed = (json.get("extensionsUsed", []) as Array) + [extension]
		return Glb.pack(json, Glb.bin(file))
	var webp: PackedByteArray = labelled.call(square.save_webp_to_buffer(true), "image/webp", "EXT_texture_webp")
	var measured := [0]
	var state := AvatarImport.state(func(_s: Vector2i) -> bool: measured[0] += 1; return true, func(img: Image) -> void: Avatar.scale_down(img, 4))
	var packed := AvatarImport.pack(AvatarModel.read(webp), state)
	var drawn: Array = packed.get("textures", [])
	check(measured[0] == 3 and not drawn.is_empty() and drawn.all(func(t: Texture2D) -> bool: return t is ImageTexture and Vector2i(t.get_size()) == Vector2i(16, 16) and t.get_image().has_mipmaps()), "WebP images are measured, shrunk and mipmapped: %d measured, %s" % [measured[0], drawn.map(func(t: Texture2D) -> Vector2: return t.get_size() if t else Vector2.ZERO)])
	var none := AvatarImport.state(func(_s: Vector2i) -> bool: return false, func(_img: Image) -> void: pass)
	AvatarImport.pack(AvatarModel.read(webp), none)
	check(AvatarImport.refused(none).begins_with("image 0"), "a WebP image past what the reader admits is refused: %s" % AvatarImport.refused(none))
	var ktx2: PackedByteArray = labelled.call(Marshalls.base64_to_raw(KTX2), "image/ktx2", "KHR_texture_basisu")
	check(Avatar.read(ktx2) == null, "a KTX2 image, which the reader measures no size of, is refused")


func _unweighted_children_keep_humanoid_bones() -> void:
	var bytes := FileAccess.get_file_as_bytes(avatar_file("crimsom-1.0.vrm"))
	var json := Glb.json(bytes)
	for bone: String in ["hips", "head"]:
		var node := int(json.extensions.VRMC_vrm.humanoid.humanBones[bone].node)
		json.nodes[node].get_or_add("children", []).append(json.nodes.size())
		json.nodes.append({"name": bone + " unweighted child", "translation": [0, 0.1, 0]})
	check(Avatar.read(Glb.pack(json, Glb.bin(bytes))) != null, "unweighted children leave hips and head bound to their skeleton bones")


func _blend_shapes_are_bounded() -> void:
	var bytes := FileAccess.get_file_as_bytes(avatar_file("crimsom-1.0.vrm"))
	var json := Glb.json(bytes)
	var prim: Dictionary = json.meshes[0].primitives[0]
	var vertices: int = json.accessors[int(prim.attributes.POSITION)].count
	var targets: Array = prim.targets
	var times := Avatar.FLOOR_BLENDED_VERTICES / (vertices * targets.size()) + 1
	var many := []
	for i in times:
		many.append_array(targets)
	prim.targets = many
	json.meshes[0].erase("weights")
	json.meshes[0].get("extras", {}).erase("targetNames")
	var heavy := Glb.pack(json, Glb.bin(bytes))
	check(Avatar.read(heavy, 0) == null and Avatar._reading == 0, "a file of %d blend shapes over %d vertices is refused with no memory to spare" % [many.size(), vertices])
	var budget := Avatar.texture_budget()
	check(Avatar.read(heavy, _to_read(heavy, budget), budget) != null and Avatar._reading == 0, "the same file is read where the memory available holds them")


func _with_images(bytes: PackedByteArray, images: Array) -> PackedByteArray:
	var json := Glb.json(bytes)
	var bin := Glb.bin(bytes)
	json.images = []
	for image: PackedByteArray in images:
		json.images.append({"bufferView": json.bufferViews.size(), "mimeType": "image/png"})
		json.bufferViews.append({"buffer": 0, "byteOffset": bin.size(), "byteLength": image.size()})
		bin.append_array(image)
		while bin.size() % 4:
			bin.append(0)
	json.buffers[0].byteLength = bin.size()
	return Glb.pack(json, bin)


## A model the core refuses names the place that kept it.
func _a_model_lacking_a_field_it_must_carry_is_refused_naming_it(bytes: PackedByteArray) -> void:
	var json := Glb.json(bytes)
	json.extensions.AW_avatar.physbones[0].erase("pull")
	var errors := Lines.new()
	OS.add_logger(errors)
	var read := Avatar.read(Glb.pack(json, Glb.bin(bytes)))
	OS.remove_logger(errors)
	var said := Array(errors.lines).filter(func(line: String) -> bool: return line.begins_with("avatar: refused:"))
	check(read == null and said.size() == 1 and "`pull`" in said[0], "a model whose PhysBone lacks its pull is refused, naming it: %s" % [said])


func _the_bespoke_fixture_takes_each_nearest_port() -> void:
	var worn := Avatar.read(Avatar.bespoke())
	var ports: Array = (worn.packed.unported as Array).map(func(r: Dictionary) -> String: return r.port) if worn != null else []
	check(ports == ["poiyomi", "liltoon", "particles", "poiyomi", "fallback"], "the bespoke fixture draws each record by the nearest port of a rule of its own: %s" % [ports])


## `bytes` with a still particle system, moving with its emitter, on each of the humanoid `bones`.
static func with_particles(bytes: PackedByteArray, bones: Array[String]) -> Dictionary:
	var json := Glb.json(bytes)
	var aw: Dictionary = json.extensions.AW_avatar
	var constant := func(v: float) -> Dictionary: return {"struct": {"minMaxState": {"int": 0}, "scalar": {"float": v}}}
	var system := {
		"InitialModule": {"struct": {"enabled": {"bool": true}, "startLifetime": constant.call(1.0), "startSize": constant.call(0.05)}},
		"EmissionModule": {"struct": {"enabled": {"bool": true}, "rateOverTime": constant.call(30.0)}},
		"looping": {"bool": true},
		"moveWithTransform": {"int": 0},
	}
	aw.particleSystems = []
	for b in bones:
		var node := int(aw.humanoid.bones[b].node)
		aw.particleSystems.append({"node": node, "system": system, "renderer": {"m_RenderMode": {"int": 0}}})
		aw.renderers.append({"node": node, "enabled": true, "materials": [0]})
	return json


## Particles that move with their emitter draw at it, however the body is placed and the avatar moved.
func _particles_draw_where_they_emit(bytes: PackedByteArray) -> void:
	var json := with_particles(bytes, ["RightHand"])
	var hand := int(json.extensions.AW_avatar.humanoid.bones.RightHand.node)
	# Turned and lifted, the model's top node sits away from the core's root, which holds it.
	json.nodes[0].rotation = [0.0, 1.0, 0.0, 0.0]
	json.nodes[0].translation = [0.3, 0.2, -0.1]
	var worn := Avatar.read(Glb.pack(json, Glb.bin(bytes)))
	check(worn != null, "a model with a particle system reads as an avatar")
	if worn == null:
		return
	var a := Avatar.open(worn, Color.WHITE)
	root.add_child(a)
	a.global_transform = Transform3D(Basis(Vector3.UP, 1.0), Vector3(10, 0, 3))
	var drawn: Array = a.find_children("*", "MultiMeshInstance3D", true, false)
	check(drawn.size() == 1, "the avatar draws its one particle system as a multimesh: %d" % drawn.size())
	if drawn.size() != 1:
		a.free()
		return
	var mm: MultiMeshInstance3D = drawn[0]
	check(mm.layers == Quality.PEOPLE_LAYER and mm.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "particles draw on the people layer, without shadows")
	var emitters := a.particles()
	check(emitters.size() == 1 and emitters[0][0] == mm and emitters[0][1] == hand and not a.on_head(hand) and a.on_head(a._head.node), "the avatar names its particles' hand, which is not on its head")
	var bone := a._skeleton.find_bone(worn.packed.bones[hand])
	var far := 0.0
	var seen := 0
	for f in 40:
		var turn := Basis(Vector3.UP, 0.05 * f)
		var eyes := Transform3D(turn, Vector3(0.02 * f, 1.5 - 0.005 * f, -0.01 * f))
		a.pose(eyes, eyes * Transform3D(Basis.IDENTITY, Vector3(-0.3, -0.5, -0.2 - 0.005 * f)), eyes * Transform3D(Basis(Vector3.RIGHT, 0.03 * f), Vector3(0.3, -0.5 + 0.004 * f, -0.2)))
		if f == 20:
			a.global_transform = Transform3D(Basis(Vector3.UP, -0.7), Vector3(-4, 1, 6))
		await process_frame
		var at := a._skeleton.global_transform * a._skeleton.get_bone_global_pose(bone).origin
		var buffer := RenderingServer.multimesh_get_buffer(mm.multimesh.get_rid())
		for i in mm.multimesh.visible_instance_count:
			far = maxf(far, (mm.global_transform * Vector3(buffer[i * 20 + 3], buffer[i * 20 + 7], buffer[i * 20 + 11])).distance_to(at))
		seen = maxi(seen, mm.multimesh.visible_instance_count)
	check(seen > 0 and far < 1e-3, "still particles draw at the hand that emits them, the body posed and the avatar moved: %d drawn, %.4f m off" % [seen, far])
	a.free()


## `bytes` is the file `worn` was read from. Bent elbows and knees move a vertex two bones share, which a rigid part or
## a lost or reordered bind misplaces; the frame runs through the evaluation core, so its pose is what `apply()` wrote.
func _skin_bends_as(worn: Avatar.Worn, what: String, bytes: PackedByteArray, tolerance: float) -> void:
	var a := Avatar.open(worn, Color.WHITE)
	root.add_child(a)
	var eyes := Transform3D(Basis.IDENTITY, Vector3(0, 1.6, 0))
	a.pose(eyes, Transform3D(), Transform3D())
	var held: Array[Transform3D] = []
	for side in ["left", "right"]:
		var shoulder := a.bone(side + "UpperArm").origin
		var reach: float = a._arms[held.size()].upper_length + a._arms[held.size()].lower_length
		held.append(Transform3D(Basis.IDENTITY, shoulder + Vector3(0.3 * signf(shoulder.x), -0.6, -0.6).normalized() * reach * 0.6))
	a.pose(eyes, held[0], held[1])
	for side in ["left", "right"]:
		var knee: Avatar.Joint = a._joints.get(side + "LowerLeg")
		if knee:
			var now := a._get_joint(knee)
			a._place(knee, Transform3D(Basis(Basis(Vector3.UP, a.torso) * Vector3.RIGHT, -1.2) * now.basis, now.origin))
	await frames(2)
	var want := _gltf_skin(a, bytes, what)
	var worst := 0.0
	var moved := 0.0
	var unmatched := 0
	var count := 0
	for mi: MeshInstance3D in a._model.find_children("*", "MeshInstance3D", true, false):
		if mi.skin == null:
			continue
		var skin := _skinned(a, mi)
		for v in skin[0].size():
			var posed: Vector3 = skin[1][v]
			var there: Variant = want.get(skin[0][v].snappedf(1e-5))
			count += 1
			if there == null:
				unmatched += 1
				continue
			worst = maxf(worst, (there as Array).map(func(p: Vector3) -> float: return p.distance_to(posed)).min())
			moved = maxf(moved, posed.distance_to(skin[0][v]))
	print("%s: %d vertices bent at elbows and knees, %.6f mm from the source's skin at worst, moved up to %.2f m" % [what, count, worst * 1000.0, moved])
	check(count > 0 and unmatched == 0, "%s: every vertex is one of the source's (%d of %d unmatched)" % [what, unmatched, count])
	check(worst <= tolerance, "%s: bent at elbows and knees, every vertex sits where the source's skin puts it: %.6f mm off at worst, within %.3f mm" % [what, worst * 1000.0, tolerance * 1000.0])
	check(moved > 0.1, "%s: and the bend moves the body (%.2f m at most)" % [what, moved])
	a.free()


## Each rest position to where the file's own skin puts it over `a`'s posed bones.
func _gltf_skin(a: Avatar, bytes: PackedByteArray, what: String) -> Dictionary:
	var json := Glb.json(bytes)
	var bin := Glb.bin(bytes)
	var sk := a._skeleton
	var at := Meshes.relative(sk, a._model)
	# Godot's glTF reader makes a bone name's forbidden characters underscores.
	var bone := func(name: String) -> int: return sk.find_bone(name.replace(":", "_").replace("/", "_"))
	var world := []
	world.resize(json.nodes.size())
	var place := func(place: Callable, n: int, parent: Transform3D) -> void:
		world[n] = parent * _node_transform(json.nodes[n])
		for c: float in json.nodes[n].get("children", []):
			place.call(place, int(c), world[n])
	# The importer turns a VRM 0.x avatar, which faces -Z, to face +Z.
	var facing := Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO) if json.get("extensions", {}).has("VRM") else Transform3D.IDENTITY
	for n: float in json.scenes[int(json.get("scene", 0))].nodes:
		place.call(place, int(n), facing)
	var resting := 0.0
	for skin: Dictionary in json.skins:
		for k: float in skin.joints:
			resting = maxf(resting, (at * sk.get_bone_global_rest(bone.call(json.nodes[int(k)].name))).origin.distance_to((world[int(k)] as Transform3D).origin))
	check(resting < 1e-4, "%s: its skeleton's joints rest where the file's nodes do (%.6f m apart)" % [what, resting])
	var out := {}
	for node: Dictionary in json.nodes:
		if not node.has("mesh") or not node.has("skin"):
			continue
		var skin: Dictionary = json.skins[int(node.skin)]
		var binds := _floats(json, bin, int(skin.inverseBindMatrices))
		var joints: Array[Transform3D] = []
		for k in skin.joints.size():
			var m := binds.slice(k * 16, k * 16 + 16)
			var ibm := Transform3D(Vector3(m[0], m[1], m[2]), Vector3(m[4], m[5], m[6]), Vector3(m[8], m[9], m[10]), Vector3(m[12], m[13], m[14]))
			joints.append(at * sk.get_bone_global_pose(bone.call(json.nodes[int(skin.joints[k])].name)) * ibm)
		for prim: Dictionary in json.meshes[int(node.mesh)].primitives:
			var position := _floats(json, bin, int(prim.attributes.POSITION))
			var bones := _floats(json, bin, int(prim.attributes.JOINTS_0))
			var weights := _floats(json, bin, int(prim.attributes.WEIGHTS_0))
			for v in position.size() / 3:
				var rest := Vector3(position[v * 3], position[v * 3 + 1], position[v * 3 + 2])
				var posed := Vector3.ZERO
				for c in 4:
					posed += joints[int(bones[v * 4 + c])] * rest * weights[v * 4 + c]
				out.get_or_add(rest.snappedf(1e-5), []).append(posed)
	return out


func _node_transform(node: Dictionary) -> Transform3D:
	if node.has("matrix"):
		var m: Array = node.matrix
		return Transform3D(Vector3(m[0], m[1], m[2]), Vector3(m[4], m[5], m[6]), Vector3(m[8], m[9], m[10]), Vector3(m[12], m[13], m[14]))
	var r: Array = node.get("rotation", [0, 0, 0, 1])
	var t: Array = node.get("translation", [0, 0, 0])
	var s: Array = node.get("scale", [1, 1, 1])
	return Transform3D(Basis(Quaternion(r[0], r[1], r[2], r[3])).scaled_local(Vector3(s[0], s[1], s[2])), Vector3(t[0], t[1], t[2]))


func _floats(json: Dictionary, bin: PackedByteArray, index: int) -> PackedFloat32Array:
	var acc: Dictionary = json.accessors[index]
	var view: Dictionary = json.bufferViews[int(acc.bufferView)]
	var width: int = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}[acc.type]
	var size: int = {5126: 4, 5121: 1, 5123: 2}[int(acc.componentType)]
	var stride: int = view.get("byteStride", width * size)
	var start := int(view.get("byteOffset", 0)) + int(acc.get("byteOffset", 0))
	var scale := 1.0 if not acc.get("normalized", false) else (255.0 if size == 1 else 65535.0)
	check(not acc.has("sparse"), "accessor %d is not sparse" % index)
	var out := PackedFloat32Array()
	out.resize(int(acc.count) * width)
	for i in int(acc.count):
		for c in width:
			var o := start + i * stride + c * size
			out[i * width + c] = bin.decode_float(o) if size == 4 else (bin[o] if size == 1 else bin.decode_u16(o)) / scale
	return out


func _built_in_reads_as_humanoid(i: int) -> void:
	var a := Avatar.open(Avatar.built_in(i), Color.RED)
	for b in ["head", "leftHand", "rightHand", "hips", "leftUpperArm", "rightLowerArm"]:
		check(a._joints.has(b) and a._skeleton.get_bone_name(a._joints[b].bone) == b, "built-in %d names its %s as VRM does" % [i, b])
	var tinted := 0
	var wrong := 0
	for mi: MeshInstance3D in a.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var shown := mi.get_active_material(s)
			var should := mi.mesh.surface_get_material(s).resource_name.begins_with("tint")
			if should and shown in a._tints and (shown as StandardMaterial3D).albedo_color == Color.RED:
				tinted += 1
			elif should or shown in a._tints:
				wrong += 1
	check(tinted > 0 and wrong == 0, "built-in %d takes the player's colour on its tint surfaces only (%d, %d wrong)" % [i, tinted, wrong])
	check((a.worn.eye - a._joints.head.rest.origin).is_equal_approx(Vector3(0, 0.12, 0.09)), "built-in %d carries its eye offset in the file: %s" % [i, a.worn.eye])
	check(a._eyes.size() == 2, "built-in %d looks by its eye bones" % i)
	a.free()


func _a_mesh_of_more_surfaces_than_drawn_is_refused() -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP])
	for surfaces: int in [RenderingServer.MAX_MESH_SURFACES, RenderingServer.MAX_MESH_SURFACES + 1]:
		var state := AvatarImport.state(func(_s: Vector2i) -> bool: return true, func(_i: Image) -> void: pass)
		var gm := GLTFMesh.new()
		gm.mesh = ImporterMesh.new()
		for i in surfaces:
			gm.mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, StandardMaterial3D.new())
		state.set_meshes([gm])
		AvatarImport.new()._import_post_parse(state)
		var why := AvatarImport.refused(state)
		if surfaces > RenderingServer.MAX_MESH_SURFACES:
			check(why.contains("materials"), "a mesh of more materials than the renderer draws of one mesh is refused, not drawn in part: %s" % why)
		else:
			check(why == "", "a mesh of as many materials as the renderer draws is read: %s" % why)


## Materials MToon does not draw are lit in the garden's light; what sees through is cut out or blended without writing
## depth.
func _materials_stand_in_the_garden() -> void:
	var kinds := {BaseMaterial3D.TRANSPARENCY_DISABLED: BaseMaterial3D.TRANSPARENCY_DISABLED, BaseMaterial3D.TRANSPARENCY_ALPHA: BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS: BaseMaterial3D.TRANSPARENCY_ALPHA, BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR: BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, BaseMaterial3D.TRANSPARENCY_ALPHA_HASH: BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR}
	for from: int in kinds:
		var m := StandardMaterial3D.new()
		m.transparency = from
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
		AvatarImport._in_garden(m)
		check(m.transparency == kinds[from] and (m.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA or m.depth_draw_mode == BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY), "a material of transparency %d draws as %d, a blended one writing no depth" % [from, m.transparency])
	var unlit := StandardMaterial3D.new()
	unlit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	unlit.metallic = 1.0
	AvatarImport._in_garden(unlit)
	check(unlit.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL and unlit.roughness == 1.0 and unlit.metallic == 0.0, "an unlit material is lit, matte, so it does not glow at night")


## Whole, a file's glTF-drawn materials keep their light a pixel, normal maps and emission, and its meshes shadow the
## garden; plain, they lose all four, on that figure alone.
func _a_plain_way_draws_cheaper(worn: Avatar.Worn) -> void:
	var ways := Avatar.ways(worn, "file")
	var plain := Avatar.drawn(worn, Color.WHITE, "file", ways[1])
	var whole := Avatar.drawn(worn, Color.WHITE, "file", ways[0])
	var seen := [[], []]
	for i in 2:
		for mi: MeshInstance3D in ([plain, whole][i] as Avatar).find_children("*", "MeshInstance3D", true, false):
			seen[i].append(mi.cast_shadow)
			for s in mi.mesh.get_surface_count():
				var m := mi.get_active_material(s)
				if m is BaseMaterial3D:
					seen[i].append(m.shading_mode == BaseMaterial3D.SHADING_MODE_PER_VERTEX and not m.normal_enabled and m.normal_texture == null and not m.emission_enabled and m.emission_texture == null)
	check(seen[0].has(true) and not seen[0].has(false) and not seen[0].has(GeometryInstance3D.SHADOW_CASTING_SETTING_ON), "plain, every glTF-drawn material is lit once a vertex without normal maps or emission, and nothing casts a shadow: %s" % [seen[0]])
	check(not seen[1].has(true) and seen[1].has(GeometryInstance3D.SHADOW_CASTING_SETTING_ON), "whole, the same file's materials are its own and its meshes shadow the garden: %s" % [seen[1]])
	plain.free()
	whole.free()
	var shared := StandardMaterial3D.new()
	var mesh := BoxMesh.new()
	mesh.material = shared
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var a := Avatar.new()
	a._kind = Avatar.Kind.PLAIN
	a._dress(mi)
	var own := mi.get_surface_override_material(0) as BaseMaterial3D
	check(shared.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL and own != null and own != shared and own.shading_mode == BaseMaterial3D.SHADING_MODE_PER_VERTEX, "a material its mesh shares is drawn plain through a copy of the figure's own")
	mi.free()
	a.free()


## A creator's fallback beside a file travels appended to it, is read with it for others' figures and shares its texture
## memory, and stands for it where the file itself is not read.
func _a_creators_fallback_travels_with_its_file() -> void:
	var dir := ProjectSettings.globalize_path("user://fallback-test")
	DirAccess.make_dir_recursive_absolute(dir)
	var file := FileAccess.get_file_as_bytes(avatar_file("crimsom-1.0.vrm"))
	var back := FileAccess.get_file_as_bytes(avatar_file("godette-0.x.vrm"))
	for named: Array in [["a.vrm", file], ["a.fallback.vrm", back]]:
		var f := FileAccess.open(dir.path_join(named[0]), FileAccess.WRITE)
		f.store_buffer(named[1])
		f.close()
	var bytes := Avatar.file_bytes(dir.path_join("a.vrm"))
	check(bytes == file + back and Avatar.split(bytes) == [file, back], "a file's bytes carry its fallback appended, split again by the file's own length")
	check(Avatar.split(file) == [file], "a file without one splits as itself")
	var own := Avatar.read(bytes)
	check(own != null and own.fallback == null, "a player's own file is read without its fallback")
	var model := FileAccess.get_file_as_bytes(Avatar.FIXTURE)
	check(Avatar.read(model + back) != null, "a model file is read with a fallback appended")
	var apart := Avatar.read(bytes, Avatar.available_memory(), Avatar.texture_budget(), true)
	check(apart != null and apart.part == "" and apart.fallback != null and apart.fallback.part == Avatar.FALLBACK, "another player's is read with it")
	var both := Avatar.read(bytes, Avatar.available_memory(), apart.texture_bytes + apart.fallback.texture_bytes, true)
	check(both.texture_bytes == apart.texture_bytes and both.fallback.texture_bytes == apart.fallback.texture_bytes, "a share holding both holds both whole: %d and %d" % [both.texture_bytes, both.fallback.texture_bytes])
	var tight := Avatar.read(bytes, Avatar.available_memory(), apart.texture_bytes, true)
	var figure := Avatar.read(back, Avatar.available_memory(), Avatar.FIGURE_TEXTURE_BYTES)
	check(tight.texture_bytes == apart.texture_bytes and tight.fallback.texture_bytes == figure.texture_bytes, "the file keeps the texture share it would have alone, its fallback with none left a figure's: %d and %d of %d" % [tight.texture_bytes, tight.fallback.texture_bytes, figure.texture_bytes])
	var heavy := _padded(file, Avatar.FLOOR_BYTES)
	var lone := Avatar.read(heavy + back, 0, Avatar.texture_budget(), true)
	check(lone != null and lone.part == Avatar.FALLBACK and lone.fallback == null, "the size floor covers file and fallback together, and where the file is past what memory reads its fallback is read alone and stands for it")
	check(Avatar.read(heavy, 0) != null, "the same file alone is read at the floor")
	var broken := file.duplicate()
	broken[20] = 0x78
	var alone := Avatar.read(broken + back, Avatar.available_memory(), Avatar.texture_budget(), true)
	check(alone != null and alone.part == Avatar.FALLBACK and Avatar.ways(alone, "k")[0].key == "k" + Avatar.FALLBACK, "where the file does not read its fallback stands for it, priced as the fallback")
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


## The scene buffer holds the square root of linear light (scripts/engine.patch), so blended MToon fits UniVRM's linear mix.
func _blended_mtoon_mixes_in_linear_light() -> void:
	var MToon := preload("res://addons/avatar_workshop/mtoon.gd")
	var record := {"shader": "mtoon", "version": "1.0", "declared": {"_AlphaMode": {"float": 2}}, "renderQueue": 3000, "blend": {"srcColor": "srcAlpha", "dstColor": "oneMinusSrcAlpha"}}
	var drawn: ShaderMaterial = MToon.materials([record], [])[0]
	check(drawn.shader.code.contains("#define SQUARE_ROOT_BLEND"), "a blended MToon material fits a linear mix over the square-root scene buffer")


## Whether a VRM file's own materials hold MToon: VRM 1.0's extension, or a VRM 0.x entry on its MToon shader.
static func path_has_mtoon(json: Dictionary) -> bool:
	return json.get("materials", []).any(func(m: Dictionary) -> bool: return m.get("extensions", {}).has("VRMC_materials_mtoon")) or json.get("extensions", {}).get("VRM", {}).get("materialProperties", []).any(func(e: Dictionary) -> bool: return e.get("shader") == "VRM/MToon")


func _within_limits(worn: Avatar.Worn, what: String, json: Dictionary) -> void:
	var targets := 0
	var authored := 0
	for m: Dictionary in json.meshes:
		targets += (m.primitives[0] as Dictionary).get("targets", []).size()
		for p: Dictionary in m.primitives:
			authored += int(json.accessors[int(p.get("indices", p.attributes.POSITION))].count) / 3
	_keeps_skins_and_shapes(worn, what, targets)
	var a := Avatar.open(worn, Color.WHITE)
	var both_sides := {}
	var filters := {}
	for m: Dictionary in json.get("materials", []):
		both_sides[m.get("name", "")] = m.get("doubleSided", false)
		var texture: Variant = m.get("pbrMetallicRoughness", {}).get("baseColorTexture", {}).get("index")
		var sampler: Variant = json.textures[int(texture)].get("sampler") if texture != null else null
		var nearest: bool = sampler != null and json.samplers[int(sampler)].get("magFilter") == 9728
		filters[m.get("name", "")] = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS if nearest else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var records: Array = worn.packed.json.get("materials", [])
	var mtoon_slots := 0
	var outline_slots := 0
	for r: Dictionary in worn.packed.json.get("renderers", []):
		for slot: Variant in r.get("materials", []):
			var record: Dictionary = records[int(slot)]
			if record.get("shader") != "mtoon":
				continue
			mtoon_slots += 1
			var d: Dictionary = record.get("declared", {})
			var width: float = d.get("_OutlineWidth", {}).get("float", 0.0)
			outline_slots += 1 if d.get("_OutlineWidthMode", {}).get("float", 0.0) in [1.0, 2.0] and width > 0.0 else 0
	var triangles := 0
	var plain := 0
	var materials := 0
	var mtoon := 0
	var outlined := 0
	var textures := {}
	for mi: MeshInstance3D in a.find_children("*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var drawn := mi.get_active_material(s)
			if drawn is ShaderMaterial and (drawn as ShaderMaterial).shader.code.contains("mtoon.gdshaderinc"):
				mtoon += 1
				outlined += 1 if drawn.next_pass != null else 0
				if drawn.get_shader_parameter("base_texture") is Texture2D:
					textures[drawn.get_shader_parameter("base_texture")] = true
			elif drawn is BaseMaterial3D:
				var m: BaseMaterial3D = drawn
				if m.albedo_texture != null:
					textures[m.albedo_texture] = true
				plain += 1 if m.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL and m.texture_filter == filters.get(m.resource_name) and m.cull_mode == (BaseMaterial3D.CULL_DISABLED if both_sides.get(m.resource_name, false) else BaseMaterial3D.CULL_BACK) and m.transparency in [BaseMaterial3D.TRANSPARENCY_DISABLED, BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, BaseMaterial3D.TRANSPARENCY_ALPHA] else 0
				materials += 1
			triangles += mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX].size() / 3
	check(triangles == authored, "%s keeps every triangle its file has (%d of %d)" % [what, triangles, authored])
	check((mtoon_slots > 0) == path_has_mtoon(json) and mtoon == mtoon_slots and outlined == outline_slots, "%s draws each MToon slot as MToon (%d of %d), outlined where its file outlines it (%d of %d)" % [what, mtoon, mtoon_slots, outlined, outline_slots])
	check(plain == materials, "%s draws its other materials' colour alone, sampled as its file's sampler says, lit a pixel, both sides only where its file says, cut out or blended where see-through (%d of %d)" % [what, plain, materials])
	check(not textures.is_empty(), "%s keeps its textures" % what)
	for tex: Texture2D in textures:
		check(tex.get_image().has_mipmaps(), "%s keeps its textures mipmapped (%dx%d)" % [what, tex.get_width(), tex.get_height()])
	a.free()


func _keeps_skins_and_shapes(worn: Avatar.Worn, what: String, targets: int) -> void:
	var a := Avatar.open(worn, Color.WHITE)
	var meshes := 0
	var skinned := 0
	var shapes := {}
	for mi: MeshInstance3D in a.find_children("*", "MeshInstance3D", true, false):
		meshes += 1
		skinned += 1 if mi.skin != null and mi.get_node_or_null(mi.skeleton) == a._skeleton else 0
		shapes[mi.mesh] = mi.mesh.get_blend_shape_count()
	check(meshes > 0 and skinned == meshes and a.find_children("*", "Skeleton3D", true, false).size() == 1, "%s stands skinned: every mesh bends over the one skeleton a pose moves (%d of %d)" % [what, skinned, meshes])
	var kept: int = shapes.values().reduce(func(n: int, k: int) -> int: return n + k, 0)
	check(kept == targets, "%s keeps every blend shape (%d of %d)" % [what, kept, targets])
	a.free()


## Where the core's last frame put a humanoid bone, in the world.
static func _evaluated(a: Avatar, name: String) -> Transform3D:
	return a._skeleton.global_transform * a._skeleton.get_bone_global_pose(a._joints[name].bone)


func _pose_puts_the_eyes_on_the_head(worn: Avatar.Worn, what: String) -> void:
	var a := Avatar.open(worn, Color.WHITE)
	root.add_child(a)
	var eyes := Transform3D(Basis(Vector3.UP, 0.7), Vector3(3, 1.7, -2))
	var l := Transform3D(Basis(Vector3.UP, 0.7), Vector3(2.75, 1.2, -2.35))
	var r := Transform3D(Basis(Vector3.UP, 0.7), Vector3(3.25, 1.2, -2.35))
	a.pose(eyes, l, r)
	a.evaluate(1.0 / 60.0)
	var head := _evaluated(a, "head")
	var seen: Vector3 = head * a._eye_to_head.affine_inverse().origin
	check(seen.distance_to(eyes.origin) < 0.001, "%s: eyes sit at the tracked head (%s vs %s)" % [what, seen, eyes.origin])
	var face: Vector3 = head.basis * a._joints.head.rest.basis.inverse() * Vector3.BACK
	check(face.normalized().dot(-eyes.basis.z) > 0.99, "%s: the face looks where the head looks" % what)
	var palms := [_evaluated(a, "leftHand") * a._arms[0].palm, _evaluated(a, "rightHand") * a._arms[1].palm]
	check(palms[0].distance_to(l.origin) < 0.001 and palms[1].distance_to(r.origin) < 0.001, "%s: the middles of the palms sit where the controllers' grips are (%s vs %s)" % [what, palms[0], l.origin])
	if a._joints.has("leftMiddleProximal"):
		var back := (l.origin - _evaluated(a, "leftHand").origin).dot(-l.basis.z)
		check(back > 0.02, "%s: the wrist sits %.3f m back from the palm, toward the elbow, not on the grip" % [what, back])
	for s in 2:
		var side: String = ["left", "right"][s]
		var hand := _evaluated(a, side + "Hand")
		var along: Vector3 = hand.basis * (a._joints[side + "Hand"].rest.basis.inverse() * (a._joints[side + "Hand"].rest.origin - a._joints[side + "LowerArm"].rest.origin))
		var held: Transform3D = [l, r][s]
		check(along.normalized().dot(-held.basis.z) > 0.99, "%s: the %s hand points where its controller points" % [what, side])
	check(_evaluated(a, "hips").origin.y < eyes.origin.y - 0.4, "%s: the body hangs below the head" % what)
	var faced: Basis = _evaluated(a, "hips").basis * a._joints.hips.rest.basis.inverse() * a._facing.inverse()
	var tipped := Basis.from_euler(Vector3(0.5, 1.1, 0.3))
	var neck := Torso.NECK * a.eye_height / Rig.EYE
	var tilted := Transform3D(tipped, Vector3(1, a.eye_height, 1) + Basis(Vector3.UP, 1.1) * neck - tipped * neck)
	a.pose(tilted, l, r)
	a.evaluate(1.0 / 60.0)
	var hips: Basis = _evaluated(a, "hips").basis * a._joints.hips.rest.basis.inverse()
	check(hips.y.is_equal_approx(Vector3.UP), "%s: the body stays upright when the head tips" % what)
	var ahead: Vector3 = hips * a._facing.inverse() * Vector3.FORWARD
	var was := faced * Vector3.FORWARD
	check(Vector2(ahead.x, ahead.z).normalized().is_equal_approx(Vector2(was.x, was.z).normalized()), "%s: and keeps facing as it was while the head turns within a neck's reach" % what)
	a.pose(Transform3D(Basis(Vector3.UP, 0.7 + Torso.TURN + 0.3), tilted.origin), l, r)
	a.evaluate(1.0 / 60.0)
	hips = _evaluated(a, "hips").basis * a._joints.hips.rest.basis.inverse()
	ahead = hips * a._facing.inverse() * Vector3.FORWARD
	check(Vector2(ahead.x, ahead.z).normalized().is_equal_approx(Vector2(-sin(1.0), -cos(1.0))), "%s: and turns once the head turns further" % what)
	a.free()


## A vertex the head bones move wholly sits at the eyes; one they move in part, on the line from the eyes to where the
## other bones put it, so the eyes see only what the body places past the near clip.
func _headless_leaves_the_eyes_clear(worn: Avatar.Worn, what: String) -> void:
	var own := Avatar.Way.new("own", worn, false, true)
	var first := (worn.packed.scene as PackedScene).instantiate()
	var skinned := first.find_children("*", "MeshInstance3D", true, false).filter(func(mi: MeshInstance3D) -> bool: return mi.skin != null)
	for mi: MeshInstance3D in skinned:
		mi.set_meta(AvatarScene.ROOT_BONE, 1)
	var scene: PackedScene = worn.packed.scene
	worn.packed.scene = PackedScene.new()
	worn.packed.scene.pack(first)
	first.free()
	while not worn.ready(own):
		OS.delay_msec(1)
	worn.packed.scene = scene
	var a := Avatar.open(worn, Color.WHITE, "", own)
	root.add_child(a)
	var whole := a._model.find_children("*", "MeshInstance3D", true, false)
	var swaying := a.swaying()
	var seen := a.layer_for_wearer()
	var eyes := Vector3(0, 1.6, 0)
	a.pose(Transform3D(Basis.IDENTITY, eyes), Transform3D(Basis.IDENTITY, Vector3(-0.25, 1.2, -0.4)), Transform3D(Basis.IDENTITY, Vector3(0.25, 1.2, -0.4)))
	a.evaluate(1.0 / 60.0)
	var head := {}
	for b in a._skeleton.get_bone_count():
		var up := b
		while up >= 0 and up != a._joints.head.bone:
			up = a._skeleton.get_bone_parent(up)
		if up >= 0:
			head[b] = true
	var at := Meshes.relative(a._skeleton, a._model)
	var hands := [_evaluated(a, "leftHand").origin, _evaluated(a, "rightHand").origin]
	var gone := 0
	var off := 0.0
	var reach := [INF, INF]
	var meshes := whole.filter(func(mi: MeshInstance3D) -> bool: return mi.visible and mi.skin != null and mi not in swaying)
	check(seen.size() == meshes.size() and seen.all(func(mi: MeshInstance3D) -> bool: return mi.get_meta(AvatarScene.ROOT_BONE, -1) == 1), "%s: the eyes' copies are placed by the model's root bone as its meshes are" % what)
	for k in seen.size():
		var mi: MeshInstance3D = meshes[k]
		var p := _skinned(a, seen[k])[1]
		var binds: Array[Transform3D] = []
		for i in mi.skin.get_bind_count():
			binds.append(at * a._skeleton.get_bone_global_pose(Meshes.bind_bone(mi.skin, i, a._skeleton)) * mi.skin.get_bind_pose(i))
		var n := 0
		for s in mi.mesh.get_surface_count():
			var arrays := mi.mesh.surface_get_arrays(s)
			var vertex: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bone: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weight: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var stride := bone.size() / vertex.size()
			for v in vertex.size():
				var body := Vector3.ZERO
				var w := 0.0
				for c in stride:
					var bind := bone[v * stride + c]
					if not head.has(Meshes.bind_bone(mi.skin, bind, a._skeleton)):
						body += binds[bind] * vertex[v] * weight[v * stride + c]
						w += weight[v * stride + c]
				var q := p[n]
				n += 1
				if w < 1e-3:
					gone += 1
					off = maxf(off, q.distance_to(eyes) * 0.1)
				elif w < 0.999 and q.distance_to(eyes) > Rig.NEAR:
					off = maxf(off, (q - eyes).normalized().cross((body / w - eyes).normalized()).length())
				for h in 2:
					reach[h] = minf(reach[h], q.distance_to(hands[h]))
	var full := [INF, INF]
	for mi: MeshInstance3D in whole:
		if mi.skin == null:
			continue
		for q in _skinned(a, mi)[1]:
			for h in 2:
				full[h] = minf(full[h], q.distance_to(hands[h]))
	print("%s: %d meshes seen headless, %d vertices at the eyes, the rest %.5f rad off where the body puts them" % [what, seen.size(), gone, off])
	check(seen.size() == meshes.size() and seen.all(func(mi: MeshInstance3D) -> bool: return mi.get_node(mi.skeleton) == a._skeleton), "%s: the headless body is drawn on the avatar's own skeleton" % what)
	check(gone > 0, "%s: headless, the head is drawn at the eyes" % what)
	check(off < deg_to_rad(0.3), "%s: and every vertex shows within a third of a degree of where the body's own bones put it (%.5f rad off)" % [what, off])
	check(reach == full, "%s: headless, the body still reaches both hands" % what)
	a.free()


## [rest, posed], in the avatar's space.
func _skinned(a: Avatar, mi: MeshInstance3D) -> Array[PackedVector3Array]:
	var at := Meshes.relative(a._skeleton, a._model)
	var binds: Array[Transform3D] = []
	for i in mi.skin.get_bind_count():
		binds.append(at * a._skeleton.get_bone_global_pose(Meshes.bind_bone(mi.skin, i, a._skeleton)) * mi.skin.get_bind_pose(i))
	return _skin(mi, binds)


static func _skin(mi: MeshInstance3D, joints: Array[Transform3D]) -> Array[PackedVector3Array]:
	var rest := PackedVector3Array()
	var posed := PackedVector3Array()
	for s in mi.mesh.get_surface_count():
		var arrays := mi.mesh.surface_get_arrays(s)
		var vertex: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bone: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weight: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var stride := bone.size() / vertex.size()
		for v in vertex.size():
			var p := Vector3.ZERO
			for c in stride:
				p += joints[bone[v * stride + c]] * vertex[v] * weight[v * stride + c]
			rest.append(vertex[v])
			posed.append(p)
	return [rest, posed]


func _arms_join_shoulders_to_hands(worn: Avatar.Worn, what: String) -> void:
	var a := Avatar.open(worn, Color.WHITE)
	root.add_child(a)
	var eyes := Transform3D(Basis.IDENTITY, Vector3(0, 1.6, 0))
	a.pose(eyes, Transform3D(), Transform3D())
	var held: Array[Transform3D] = []
	for side in ["left", "right"]:
		var upper: Avatar.Joint = a._joints[side + "UpperArm"]
		var reach: float = upper.rest.origin.distance_to(a._joints[side + "LowerArm"].rest.origin) + a._joints[side + "LowerArm"].rest.origin.distance_to(a._joints[side + "Hand"].rest.origin)
		var shoulder := a.bone(side + "UpperArm").origin
		held.append(Transform3D(Basis.IDENTITY, shoulder + Vector3(0.3 * signf(shoulder.x), -0.6, -0.6).normalized() * reach * 0.7))
	a.pose(eyes, held[0], held[1])
	a.evaluate(1.0 / 60.0)
	var bent := 0
	for side in ["left", "right"]:
		var upper: Avatar.Joint = a._joints[side + "UpperArm"]
		var lower: Avatar.Joint = a._joints[side + "LowerArm"]
		var hand: Avatar.Joint = a._joints[side + "Hand"]
		var s := _evaluated(a, side + "UpperArm").origin
		var e := _evaluated(a, side + "LowerArm").origin
		var h := _evaluated(a, side + "Hand").origin
		check(absf(s.distance_to(e) - upper.rest.origin.distance_to(lower.rest.origin)) < 0.002, "%s: the %s upper arm keeps its length" % [what, side])
		check(absf(e.distance_to(h) - lower.rest.origin.distance_to(hand.rest.origin)) < 0.002 or s.distance_to(h) > 0.95 * (s.distance_to(e) + e.distance_to(h)), "%s: the %s forearm reaches its hand" % [what, side])
		if s.distance_to(h) < 0.95 * (s.distance_to(e) + e.distance_to(h)):
			check(e.y < (s.y + h.y) * 0.5, "%s: the %s elbow hangs down" % [what, side])
			check(signf(e.x - (s.x + h.x) * 0.5) == signf(s.x), "%s: the %s elbow points out" % [what, side])
			bent += 1
	check(bent == 2, "%s: both arms bend to reach hands held close" % what)
	a.free()


func _fingers_curl_into_the_palm(worn: Avatar.Worn, what: String) -> void:
	var a := Avatar.open(worn, Color.WHITE)
	root.add_child(a)
	a.evaluate(0.0)
	var at := func(b: String) -> Vector3: return _evaluated(a, b).origin
	var tips := {}
	for side in ["left", "right"]:
		for finger in ["Thumb", "Index", "Little"]:
			if a._joints.has(side + finger + "Distal"):
				tips[side + finger + "Distal"] = at.call(side + finger + "Distal")
	check(tips.size() == 6, "%s has a thumb, index and little finger on each hand: %s" % [what, tips.keys()])
	var closed := PackedFloat32Array()
	closed.resize(10)
	closed.fill(1.0)
	a.curl(closed)
	a.evaluate(1.0 / 60.0)
	for tip: String in tips:
		var hand: Vector3 = at.call(("left" if tip.begins_with("left") else "right") + "Hand")
		var now: Vector3 = at.call(tip)
		check(now.y < tips[tip].y - (0.003 if tip.contains("Thumb") else 0.01), "%s: the curled %s folds under the hand: %.3f m down" % [what, tip, tips[tip].y - now.y])
		if tip.contains("Thumb"):
			var little: Vector3 = at.call(tip.replace("Thumb", "Little").replace("Distal", "Proximal"))
			check(now.distance_to(little) < tips[tip].distance_to(little) - 0.01, "%s: the curled %s closes across the palm" % [what, tip])
		else:
			check(now.distance_to(hand) < 0.8 * tips[tip].distance_to(hand), "%s: the curled %s folds back toward the wrist" % [what, tip])
	closed.fill(0.0)
	a.curl(closed)
	a.evaluate(1.0 / 60.0)
	for tip: String in tips:
		check((at.call(tip) as Vector3).is_equal_approx(tips[tip]), "%s: the %s straightens with its curl undone" % [what, tip])
	a.free()


## A minute and more of frames leaves each finger, eye and limb root the size and place its file gives it.
func _joints_hold_their_size(what: String, a: Avatar) -> void:
	root.add_child(a)
	var eyes := Transform3D(Basis.IDENTITY, Vector3(0, a.eye_height, 0))
	var half := PackedFloat32Array()
	half.resize(10)
	half.fill(0.5)
	a.curl(half)
	for n in 5000:
		var sway := 0.1 * sin(n / 30.0)
		a.pose(eyes, eyes * Avatar.AT_SIDES[0].translated(Vector3(0, sway, -0.3)), eyes * Avatar.AT_SIDES[1].translated(Vector3(0, -sway, -0.3)))
		a.evaluate(1.0 / 60.0)
	var sk := a._skeleton
	var turned := a._joints.keys().filter(func(j: String) -> bool: return ["Distal", "Intermediate", "Proximal", "Eye", "UpperArm", "UpperLeg"].any(j.ends_with))
	check(turned.any(func(j: String) -> bool: return j.ends_with("Distal")), "%s has fingers" % what)
	for j: String in turned:
		var b: int = a._joints[j].bone
		var rest := sk.get_bone_rest(b)
		check(sk.get_bone_pose_scale(b).distance_to(rest.basis.get_scale()) < 1e-4 and sk.get_bone_pose_position(b).distance_to(rest.origin) < 1e-4, "%s: the %s holds its size and place: %s at %s, %s at %s in its file" % [what, j, sk.get_bone_pose_scale(b), sk.get_bone_pose_position(b), rest.basis.get_scale(), rest.origin])
	a.free()


## VRM 0.x faces -Z and VRM 1.0 +Z.
func _both_versions_stand_alike() -> void:
	var at := Transform3D(Basis(Vector3.UP, 0.4), Vector3(1, 1.6, 2))
	var l := Transform3D(Basis(Vector3.UP, 0.4), Vector3(0.8, 1.1, 1.7))
	var r := Transform3D(Basis(Vector3.UP, 0.4), Vector3(1.3, 1.1, 1.8))
	var posed := []
	for path in SAMPLES.slice(0, 2):
		var a := Avatar.open(Avatar.read(FileAccess.get_file_as_bytes(avatar_file(path))), Color.WHITE)
		root.add_child(a)
		a.pose(at, l, r)
		a.evaluate(1.0 / 60.0)
		posed.append(["hips", "leftLowerArm", "rightUpperArm", "leftHand"].map(func(b: String) -> Vector3: return _evaluated(a, b).origin))
		a.free()
	for k in 4:
		check(posed[0][k].distance_to(posed[1][k]) < 0.01, "VRM 1.0 and 0.x stand alike (%d: %s vs %s)" % [k, posed[0][k], posed[1][k]])


func _eye_bones_follow_the_look(worn: Avatar.Worn, what: String) -> void:
	var a := Avatar.open(worn, Color.WHITE)
	root.add_child(a)
	var at := Transform3D(Basis(Vector3.UP, 0.7), Vector3(3, 1.7, -2))
	var turned := func(e: Array) -> Quaternion: return a._skeleton.get_bone_pose_rotation((e[0] as Avatar.Joint).bone)
	var points := func(e: Array) -> Vector3: return a._skeleton.global_basis * a._skeleton.get_bone_global_pose((e[0] as Avatar.Joint).bone).basis * (e[0] as Avatar.Joint).rest.basis.inverse() * Vector3.BACK
	var look := func(toward: Vector3) -> void:
		a.pose(at, at, at, toward)
		a.evaluate(1.0 / 60.0)
	look.call(Vector3.FORWARD)
	for e: Array in a._eyes:
		check((turned.call(e) as Quaternion).angle_to(e[1]) < 1e-3, "%s: an eye looks ahead by default" % what)
	var left: Array = a._eyes[0]
	var outer := (left[1] as Quaternion).inverse() * (left[2] as Quaternion)
	look.call(Vector3.FORWARD.rotated(Vector3.UP, outer.get_angle() * 0.5))
	var half := (left[1] as Quaternion).inverse() * (turned.call(left) as Quaternion)
	check(absf(half.get_angle() - outer.get_angle() * 0.5) < 1e-3 and (points.call(left) as Vector3).dot(at.basis.x) < 0.0, "%s: looking left by half the left eye's range, it turns left by half: %.4f of %.4f rad" % [what, half.get_angle(), outer.get_angle()])
	look.call(Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(80.0)))
	check(a._eyes.all(func(e: Array) -> bool: return (turned.call(e) as Quaternion).angle_to(e[2]) < 1e-3), "%s: a look past the range turns each eye no further than its descriptor's left" % what)
	look.call(Vector3.FORWARD.rotated(Vector3.RIGHT, deg_to_rad(80.0)))
	check(a._eyes.all(func(e: Array) -> bool: return (turned.call(e) as Quaternion).angle_to(e[4]) < 1e-3) and (points.call(left) as Vector3).y > 0.0, "%s: looking up, the eyes turn up, clamped" % what)
	a.free()


func _hidden_avatars_pause() -> void:
	var worn := Avatar.read(FileAccess.get_file_as_bytes(avatar_file("godette-0.x.vrm")))
	var holder := Node3D.new()
	holder.hide()
	root.add_child(holder)
	var wheel := Node3D.new()
	wheel.top_level = true
	holder.add_child(wheel)
	var a := Avatar.open(worn, Color.WHITE)
	var player := Node.new()
	a.add_child(player)
	wheel.add_child(a)
	check(not a.can_process() and not player.can_process(), "an avatar added under a hidden node does not process, nor do its children")
	holder.show()
	check(a.can_process() and player.can_process(), "showing it resumes its processing")
	holder.hide()
	check(not a.can_process() and not player.can_process(), "hiding it again pauses it")
	holder.free()
	var shown := Avatar.open(worn, Color.WHITE)
	root.add_child(shown)
	check(shown.can_process(), "an avatar added where it is seen processes")
	shown.free()


func _a_plug_bends_into_another_avatars_socket() -> void:
	var plug := Avatar.open(Avatar.read(_sps(true)), Color.WHITE)
	var host := Avatar.open(Avatar.read(_sps(false)), Color.WHITE)
	var avatars := {1: plug, 2: host}
	for a: Avatar in avatars.values():
		root.add_child(a)
		a.stand()
	plug.position = Vector3(0, 0, -0.1)
	var bend := func(a: Avatar) -> float:
		for _i in 2:
			Avatar.exchange(avatars)
			for b: Avatar in avatars.values():
				if b.is_visible_in_tree():
					b.evaluate(1.0 / 60.0)
		var table: Variant = (a.find_child("Plug", true, false) as MeshInstance3D).get_surface_override_material(0).get_shader_parameter("sps_frame")
		check(table is Vector4, "%s's plug draws with the bending shader" % a.name)
		return table.x if table is Vector4 else NAN
	check(bend.call(plug) > 0.0, "a plug with no socket of its own bends into another avatar's socket in reach")
	check(bend.call(host) > 0.0, "and the other avatar's own plug bends into its own socket")
	host.hide()
	check(bend.call(plug) == 0.0 and plug.others.is_empty(), "a hidden avatar's socket bends no one's plug")
	host.show()
	Avatar.exchange(avatars)
	check(plug.others.is_empty(), "nor does one shown again before it is evaluated where it stands")
	var holder := Node3D.new()
	root.add_child(holder)
	host.reparent(holder)
	holder.hide()
	check(bend.call(plug) == 0.0 and plug.others.is_empty(), "nor does one under a hidden node")
	holder.show()
	host.position = Vector3(0, 0, 5)
	check(bend.call(plug) == 0.0 and not plug.others.is_empty(), "nor does one out of reach")
	plug.free()
	holder.free()


## The synthetic plug and socket fixture, its socket's renderer off when `without_socket`.
func _sps(without_socket: bool) -> PackedByteArray:
	var bytes := FileAccess.get_file_as_bytes(avatar_file("sps.glb"))
	var json := Glb.json(bytes)
	for r: Dictionary in json.extensions.AW_avatar.renderers:
		if (json.nodes[int(r.node)].name as String).begins_with("Socket"):
			r.enabled = r.enabled and not without_socket
	return Glb.pack(json, Glb.bin(bytes))


func _a_folded_hand_reaches_the_skeleton() -> void:
	var a := Avatar.open(Avatar.built_in(0), Color.WHITE)
	root.add_child(a)
	a.stand()
	a.fold(0)
	a.evaluate(1.0 / 60.0)
	check(a.folded(0) and not a.folded(1) and _evaluated(a, "leftHand").basis.get_scale().x < 0.01 and _evaluated(a, "rightHand").basis.get_scale().x > 0.9, "a folded hand shrinks into its wrist through the frame; the other keeps its size")
	a.stand()
	a.evaluate(1.0 / 60.0)
	check(not a.folded(0) and _evaluated(a, "leftHand").basis.get_scale().x > 0.9, "the next pose unfolds it")
	a.free()


func _read_skins_bind_only_weighed_bones() -> void:
	var weighed := func(mesh: Mesh, skin: Skin) -> bool:
		var used := {}
		for surface in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface)
			for k in (arrays[Mesh.ARRAY_BONES] as PackedInt32Array).size():
				if arrays[Mesh.ARRAY_WEIGHTS][k] > 0.0:
					used[arrays[Mesh.ARRAY_BONES][k]] = true
		return used.size() == skin.get_bind_count()
	var bytes := FileAccess.get_file_as_bytes(avatar_file("godette-0.x.vrm"))
	var joints: int = (Glb.json(bytes).skins as Array).map(func(skin: Dictionary) -> int: return (skin.joints as Array).size()).max()
	var a := Avatar.open(Avatar.read(bytes), Color.WHITE)
	var skinned := a.find_children("*", "MeshInstance3D", true, false).filter(func(mi: MeshInstance3D) -> bool: return mi.skin != null)
	check(not skinned.is_empty() and skinned.all(func(mi: MeshInstance3D) -> bool: return weighed.call(mi.mesh, mi.skin)), "a read avatar's skins bind only the bones its vertices weigh")
	check(skinned.any(func(mi: MeshInstance3D) -> bool: return mi.skin.get_bind_count() < joints), "the sample's file binds bones its vertices do not weigh, so reading it compacts: %d joints" % joints)
	a.free()
	var importer := ImporterMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.RIGHT, Vector3.UP])
	arrays[Mesh.ARRAY_BONES] = PackedInt32Array([2, 0, 0, 0, 2, 0, 0, 0, 3, 0, 0, 0])
	arrays[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array([1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0])
	arrays[Mesh.ARRAY_CUSTOM0] = PackedFloat32Array([0, 1, 2, 3, 4, 5])
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, null, "", Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var skin := Skin.new()
	for b in 4:
		skin.add_bind(b, Transform3D.IDENTITY.translated(Vector3.UP * b))
	var out: Array = AvatarImport.compact(importer, skin)
	check(importer.get_surface_arrays(0)[Mesh.ARRAY_BONES] == arrays[Mesh.ARRAY_BONES], "compacting leaves the mesh it read unchanged")
	var kept: Skin = out[1]
	var bones: PackedInt32Array = (out[0] as ImporterMesh).get_surface_arrays(0)[Mesh.ARRAY_BONES]
	check(kept.get_bind_count() == 2 and kept.get_bind_bone(bones[0]) == 2 and kept.get_bind_bone(bones[8]) == 3, "compacting keeps the weighed bones, each vertex still bound to its own")
	var built := (out[0] as ImporterMesh).get_mesh()
	check(built.get_surface_count() == 1 and built.surface_get_arrays(0)[Mesh.ARRAY_CUSTOM0] == arrays[Mesh.ARRAY_CUSTOM0], "and a surface's further texture coordinates")
