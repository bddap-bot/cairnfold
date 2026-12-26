extends "res://../tests/support/suite.gd"

## The shot itself needs a renderer; demo/photo.json takes photos on the desktop.

const AvatarTest = preload("res://../tests/test_avatar.gd")

var terrain := Terrain.new()


func _initialize() -> void:
	terrain.install()
	await process_frame
	await _the_screen_shows_the_lens_while_a_hand_holds_the_camera()
	await _the_lens_sees_the_body_and_the_wearer_sees_springs()
	_the_eyes_see_particles_off_the_head_with_the_body()
	_the_lens_turns_as_the_hand_turns_roll_included()
	await _the_selfie_camera_looks_back_at_its_holder()
	_player_data_lives_outside_the_app()
	_a_photo_is_drawn_finest_and_the_headset_as_the_ladder_allows()
	_a_photo_is_drawn_in_tiles_that_make_up_its_frame()
	await _the_eyes_draw_the_black_alone_while_it_holds()
	_a_photo_is_of_a_canvas_filling_its_frame_face_on()
	await _holding_the_trigger_records_until_it_is_let_go()
	finish()


func _screen_shows(tool: PhotoTool, hand: Hand) -> bool:
	return tool._previews.has(hand) and PhotoTool.screen(hand, hand.tool).albedo_texture == tool._previews[hand].get_texture()


func _dark(hand: Hand) -> bool:
	return PhotoTool.CAMERAS.all(func(t: Hand.Tool) -> bool: return PhotoTool.screen(hand, t).albedo_texture == null)


func _the_screen_shows_the_lens_while_a_hand_holds_the_camera() -> void:
	check(ToolWheel.paths(Hand.TREE).has(Hand.Tool.CAMERA), "the camera is on the wheel")
	var rig := Rig.new(terrain)
	root.add_child(rig)
	var tool := PhotoTool.new(rig)
	root.add_child(tool)
	await process_frame
	check(tool.holders().is_empty() and tool._previews.is_empty() and tool._photo == null, "no view is rendered for a camera nobody holds")
	check(_dark(rig.right) and _dark(rig.left), "an unheld camera's screen is dark")
	rig.right.tool = Hand.Tool.CAMERA
	var drawn := 0
	for i in PhotoTool.PREVIEW_EVERY * 4:
		await process_frame
		drawn += int(tool._previews[rig.right].render_target_update_mode == SubViewport.UPDATE_ONCE)
		tool._previews[rig.right].render_target_update_mode = SubViewport.UPDATE_DISABLED
	check(_screen_shows(tool, rig.right), "the screen shows the lens's view while the camera is held")
	check(drawn == 4, "the preview is drawn on one frame in %d: %d of %d" % [PhotoTool.PREVIEW_EVERY, drawn, PhotoTool.PREVIEW_EVERY * 4])
	_the_lens_sees_as_far_as_the_eye(rig, tool)
	rig.left.tool = Hand.Tool.CAMERA
	rig.left.position = Vector3(-0.3, 1.2, -0.3)
	rig.right.position = Vector3(0.3, 1.2, -0.3)
	rig.right.rotation = Vector3(0, PI * 0.5, 0)
	var drawn_on := {rig.left: [], rig.right: []}
	for i in PhotoTool.PREVIEW_EVERY * 4:
		await process_frame
		for h in drawn_on:
			if tool._previews[h].render_target_update_mode == SubViewport.UPDATE_ONCE:
				drawn_on[h].append(i)
			tool._previews[h].render_target_update_mode = SubViewport.UPDATE_DISABLED
	check(tool.holders().size() == 2, "both hands can hold a camera")
	check(_screen_shows(tool, rig.left) and _screen_shows(tool, rig.right) and PhotoTool.screen(rig.left, Hand.Tool.CAMERA) != PhotoTool.screen(rig.right, Hand.Tool.CAMERA), "each camera's screen shows its own preview")
	check(tool._previews[rig.left].get_texture() != tool._previews[rig.right].get_texture(), "and the two previews are two textures")
	var left_cam: Camera3D = tool._previews[rig.left].get_child(0)
	var right_cam: Camera3D = tool._previews[rig.right].get_child(0)
	check(left_cam.global_transform.is_equal_approx(PhotoTool.lens(rig.left)) and right_cam.global_transform.is_equal_approx(PhotoTool.lens(rig.right)), "each drawn from its own lens")
	check(drawn_on[rig.left].size() == 2 and drawn_on[rig.right].size() == 2 and drawn_on[rig.left].all(func(f: int) -> bool: return not f in drawn_on[rig.right]), "taking turns, on frames of their own: %s" % [drawn_on])
	rig.right.tool = Hand.Tool.WALLS
	await process_frame
	check(_dark(rig.right) and _screen_shows(tool, rig.left), "putting one camera away darkens its screen alone")
	rig.left.picking = true
	await process_frame
	check(tool.holders().is_empty() and _dark(rig.left), "the screen goes dark while the hand holding it picks from its wheel")
	rig.left.picking = false
	await process_frame
	check(_screen_shows(tool, rig.left), "and shows the view again after")
	rig.left.tool = Hand.Tool.FLOWERS
	await process_frame
	check(_dark(rig.left), "and goes dark when the camera is put away")


func _the_lens_sees_as_far_as_the_eye(rig: Rig, tool: PhotoTool) -> void:
	var at := Transform3D(Basis.IDENTITY, Vector3(0, 1.6, 0))
	rig.head.global_transform = at
	var photo := tool._viewport(PhotoTool.PHOTO_SIZE, Viewport.MSAA_4X)
	var far := 0.0
	for d in range(10, 2000, 10):
		if rig.head.is_position_in_frustum(at * Vector3(0, 0, -d)):
			far = d
	check(far > 100.0, "the eye sees past the meadow: %d m" % far)
	for lens: SubViewport in [tool._previews[rig.right], photo]:
		var cam: Camera3D = lens.get_child(0)
		cam.global_transform = at
		var dropped := []
		for d in range(10, int(far) + 1, 10):
			if not cam.is_position_in_frustum(at * Vector3(0, 0, -d)):
				dropped.append(d)
		check(dropped.is_empty(), "the %s shows what the eye sees out to %d m; it drops %s m" % [lens.size, far, dropped])
	photo.queue_free()


func _the_eyes_see_particles_off_the_head_with_the_body() -> void:
	var rig := Rig.new(terrain)
	root.add_child(rig)
	var fixture := FileAccess.get_file_as_bytes(Avatar.FIXTURE)
	var json := AvatarTest.with_particles(fixture, ["RightHand", "Head"])
	rig.wear(Avatar.open(Avatar.read(Glb.pack(json, Glb.bin(fixture))), Color.RED))
	var emitters := rig.body.particles()
	var off_head := emitters.filter(func(p: Array) -> bool: return not rig.body.on_head(p[1]))
	check(emitters.size() == 2 and off_head.size() == 1, "the avatar's hand and head each emit particles: %d, %d off the head" % [emitters.size(), off_head.size()])
	if emitters.size() != 2 or off_head.size() != 1:
		rig.free()
		return
	var hand: MultiMeshInstance3D = off_head[0][0]
	var head: MultiMeshInstance3D = (emitters[1][0] if emitters[0][0] == hand else emitters[0][0])
	rig.left.tool = Hand.Tool.NONE
	var layers := []
	for tool in [Hand.Tool.NONE, Hand.Tool.WALLS, Hand.Tool.NONE]:
		rig.right.tool = tool
		rig.pose_body()
		layers.append([hand.layers, head.layers])
	var both := Quality.EYES_LAYER | Quality.SELF_LAYER
	check(layers == [[both, Quality.SELF_LAYER], [Quality.SELF_LAYER, Quality.SELF_LAYER], [both, Quality.SELF_LAYER]], "the eyes see the hand's particles with the body, never the head's, and the lenses always see both: %s" % [layers])
	rig.free()


func _the_lens_sees_the_body_and_the_wearer_sees_springs() -> void:
	var rig := Rig.new(terrain)
	root.add_child(rig)
	var tool := PhotoTool.new(rig)
	root.add_child(tool)
	rig.wear(Avatar.open(Avatar.built_in(0), Color.RED))
	var meshes := rig.body.find_children("*", "VisualInstance3D", true, false)
	var chain_meshes := rig.body.swaying()
	check(not chain_meshes.is_empty() and chain_meshes.all(func(v: VisualInstance3D) -> bool: return v.layers & rig.head.cull_mask), "the wearer sees their grabbable spring parts")
	check(not meshes.is_empty() and meshes.all(func(v: VisualInstance3D) -> bool: return v in chain_meshes or v.layers == Quality.SELF_LAYER or v in rig._seen), "the remaining body draws on the photo layer alone, whole")
	check(not rig._seen.is_empty() and rig._seen.all(func(v: VisualInstance3D) -> bool: return v.layers == Quality.EYES_LAYER), "and headless on the eyes' layer alone")
	rig.left.tool = Hand.Tool.NONE
	rig.right.tool = Hand.Tool.NONE
	rig.pose_body()
	var bare := rig._seen.all(func(v: VisualInstance3D) -> bool: return v.visible)
	rig.right.tool = Hand.Tool.WALLS
	rig.pose_body()
	check(bare and rig._seen.all(func(v: VisualInstance3D) -> bool: return not v.visible), "the eyes see the body while both hands are empty, and not while one holds a tool")
	check(not rig.head.cull_mask & Quality.SELF_LAYER and rig.head.cull_mask & Quality.EYES_LAYER and not Quality.VIEW_MASK & Quality.EYES_LAYER and not Quality.PHOTO_MASK & Quality.EYES_LAYER and not Quality.MIRROR_MASK & Quality.EYES_LAYER, "the eyes see the body headless, and the lenses and mirror see it whole")
	check(rig.head.cull_mask & Quality.SELF_LAYER == 0, "the player's eyes exclude the body photo layer")
	var icons := rig.right.find_children("*", "VisualInstance3D", true, false)
	check(not icons.is_empty() and icons.all(func(v: VisualInstance3D) -> bool: return v.layers & rig.head.cull_mask and not v.layers & Quality.SELF_LAYER), "while they still see the tool wheel")
	rig.head.position = Vector3(0.4, 1.6, 0.2)
	rig.right.transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0.6, 1.3, -0.4))
	rig.right.tool = Hand.Tool.CAMERA
	rig.left.tool = Hand.Tool.NONE
	await frames(PhotoTool.PREVIEW_EVERY)
	var cam: Camera3D = tool._previews[rig.right].get_child(0)
	check(rig.body.visible and cam.cull_mask & Quality.SELF_LAYER != 0, "the lens sees the avatar while the camera is held")
	var seen: Vector3 = rig.body.bone("head") * rig.body._eye_to_head.affine_inverse().origin
	check(seen.distance_to(rig.head.global_position) < 0.001, "the avatar's eyes are at the player's head")
	var holding := rig.body.bone("rightHand")
	check(holding.origin.distance_to(rig.right.global_position) < 0.001, "and its hand holds the camera")
	check(holding.basis.get_scale().x < 0.01 and rig.body.bone("leftHand").basis.get_scale().x > 0.9, "folded into its wrist, so no finger reaches in front of the lens, while an empty hand keeps its fingers")
	rig.wear(Avatar.open(Avatar.built_in(1), Color.RED))
	await process_frame
	check(rig.body.visible and rig.find_children("*", "Avatar", false, false).size() == 1, "a newly worn avatar replaces the last")
	rig.right.tool = Hand.Tool.WALLS
	await process_frame
	check(rig.body.visible, "spring parts remain visible when the camera is put away")
	rig.queue_free()
	tool.queue_free()


func _the_lens_turns_as_the_hand_turns_roll_included() -> void:
	var hand := Node3D.new()
	root.add_child(hand)
	for roll in [-90.0, -20.0, 0.0, 35.0, 90.0]:
		for pitch in [-89.0, -10.0, 0.0, 30.0, 89.0]:
			var b := Basis(Vector3.UP, 0.7) * Basis(Vector3.RIGHT, deg_to_rad(pitch)) * Basis(Vector3.BACK, deg_to_rad(roll))
			hand.global_transform = Transform3D(b, Vector3(1, 1.2, 3))
			var lens := PhotoTool.lens(hand)
			check(lens.basis.is_equal_approx(b), "the lens turns with the hand at roll %d, pitch %d" % [roll, pitch])
			check(lens.origin.is_equal_approx(hand.global_transform * (Hand.TOP + ToolModels.CAMERA_LENS)), "the lens sits on the camera at roll %d, pitch %d" % [roll, pitch])
	hand.free()


func _the_selfie_camera_looks_back_at_its_holder() -> void:
	var paths := ToolWheel.paths(Hand.TREE)
	check(paths[Hand.Tool.SELFIE].size() == 3 and paths[Hand.Tool.SELFIE].slice(0, -1) == paths[Hand.Tool.CAMERA].slice(0, -1), "the selfie camera opens from the camera's own entry on the wheel: %s, %s" % [paths[Hand.Tool.SELFIE], paths[Hand.Tool.CAMERA]])
	var rig := Rig.new(terrain)
	root.add_child(rig)
	var tool := PhotoTool.new(rig)
	root.add_child(tool)
	rig.wear(Avatar.open(Avatar.built_in(0), Color.RED))
	rig.head.position = Vector3(0, 1.6, 0)
	rig.right.transform = Transform3D(Basis(Vector3.RIGHT, 0.2), Vector3(0.15, 1.5, -0.55))
	rig.right.tool = Hand.Tool.SELFIE
	await frames(PhotoTool.PREVIEW_EVERY)
	var lens := PhotoTool.lens(rig.right)
	var to_head := (rig.head.global_position - lens.origin).normalized()
	check(to_head.dot(-lens.basis.z) > 0.8, "held out, its lens looks back at the holder's head: %.2f" % to_head.dot(-lens.basis.z))
	check(lens.basis.y.dot(rig.right.global_basis.y) > 0.999, "its view is upright as the camera is")
	var lift := (lens.origin - rig.right.global_transform * Hand.TOP).dot(rig.right.global_basis.y)
	check(lift >= ToolModels.SELFIE_LIFT, "its lens stands above the hand, so the shot frames the face over the arm: %.3f m" % lift)
	var cam: Camera3D = tool._previews[rig.right].get_child(0)
	check(_screen_shows(tool, rig.right) and cam.global_transform.is_equal_approx(lens), "its screen shows what its lens sees")
	check(rig.body.visible and cam.cull_mask & Quality.SELF_LAYER != 0 and cam.is_position_in_frustum(rig.body.bone("head").origin), "which is the holder's own avatar, head and all")
	var near := []
	for v: VisualInstance3D in rig.find_children("*", "VisualInstance3D", true, false):
		if v.is_visible_in_tree() and v.layers & cam.cull_mask and not rig.body.is_ancestor_of(v):
			var a := v.get_aabb()
			for c in 8:
				if cam.is_position_in_frustum(v.global_transform * a.get_endpoint(c)):
					near.append(v.name)
					break
	check(near.is_empty(), "nothing on the controller lies in the lens's view: %s" % [near])
	var screen := PhotoTool.screen(rig.right, Hand.Tool.SELFIE)
	check(screen.uv1_scale == Vector3.ONE and screen.uv1_offset == Vector3.ZERO, "shown unmirrored, as the photo is")
	rig.right.tool = Hand.Tool.CAMERA
	await process_frame
	check(_screen_shows(tool, rig.right), "and the camera's own screen shows its lens's view")
	rig.queue_free()
	tool.queue_free()


func _player_data_lives_outside_the_app() -> void:
	check(Main.photos_folder() == "user://photos" and Main.photos_folder(false) == "user://photos" and Main.player_path("garden.save") == "user://garden.save", "off Android, photos and the garden stay in user data")
	var pictures := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES, true)
	check(pictures.is_absolute_path() and Main.photos_folder(true) == pictures.path_join("Cairnfold"), "on Android, photos go to Cairnfold in the shared Pictures folder: %s" % Main.photos_folder(true))

## As Easel.canvas_frame gives it.
static func _canvas_at(at: Vector3, facing: Vector3) -> Transform3D:
	return Transform3D(Basis.looking_at(-facing), at)


func _a_photo_is_of_a_canvas_filling_its_frame_face_on() -> void:
	var lens := Transform3D(Basis.IDENTITY, Vector3(0, 1.3, 5))
	var half := tan(deg_to_rad(PhotoTool.FOV) * 0.5)
	var frame := Vector2(float(PhotoTool.PHOTO_SIZE.x) / PhotoTool.PHOTO_SIZE.y * half, half) * 2.0
	var fills := Brushwork.METRES.y / frame.y
	var close := PhotoTool.coverage(lens, _canvas_at(Vector3(0, 1.3, 5 - fills), Vector3.BACK))
	check(absf(close - Brushwork.METRES.x / (frame.x * fills)) < 1e-3, "a canvas whose height fills the frame covers its width's share of it: %.3f" % close)
	check(close >= PhotoTool.SUBJECT, "and is what the photo is of")
	var near := PhotoTool.coverage(lens, _canvas_at(Vector3(0, 1.3, 4.6), Vector3.BACK))
	check(absf(near - 1.0) < 1e-3, "a canvas closer than that covers the whole frame: %.3f" % near)
	var wide := PhotoTool.coverage(lens, _canvas_at(Vector3(0, 1.3, -5), Vector3.BACK))
	check(wide > 0.0 and wide < PhotoTool.SUBJECT, "ten metres off, in view, it is not what a wide shot is of: %.3f" % wide)
	var back := PhotoTool.coverage(lens, _canvas_at(Vector3(0, 1.3, 5 - fills), Vector3.FORWARD))
	check(back < 0.0 and absf(back + close) < 1e-3, "its back covers the frame as much, and counts against it: %.3f" % back)
	var edge := PhotoTool.coverage(lens, _canvas_at(Vector3(0, 1.3, 5 - fills), Vector3.RIGHT))
	check(absf(edge) < 1e-3, "edge on it covers nothing: %.4f" % edge)
	var tilted := PhotoTool.coverage(lens, _canvas_at(Vector3(0, 1.3, 5 - fills), Vector3(1, 0, 1).normalized()))
	check(tilted > 0.0 and tilted < close, "turned half away it covers less: %.3f" % tilted)
	var behind := PhotoTool.coverage(lens, _canvas_at(Vector3(0, 1.3, 7), Vector3.BACK))
	check(behind == 0.0, "behind the lens it covers nothing")
	var aside := PhotoTool.coverage(lens, _canvas_at(Vector3(frame.x * fills * 0.5, 1.3, 5 - fills), Vector3.BACK))
	check(absf(aside - close * 0.5) < 1e-3, "half out of the frame, half of it counts: %.3f" % aside)
	var through := PhotoTool.coverage(lens, _canvas_at(Vector3(0.4, 1.3, 5), Vector3(-1, 0, 0.3).normalized()))
	check(through > 0.0 and through < 1.0, "half behind the lens, what lies ahead of it counts: %.3f" % through)


func _a_photo_is_drawn_in_tiles_that_make_up_its_frame() -> void:
	var size := PhotoTool.PHOTO_SIZE
	const step := 40
	var seen := {}
	var overlaps := 0
	for rect in PhotoTool.tiles():
		for y in range(rect.position.y, rect.end.y, step):
			for x in range(rect.position.x, rect.end.x, step):
				overlaps += int(seen.has(Vector2i(x, y)))
				seen[Vector2i(x, y)] = true
	check(overlaps == 0 and seen.size() == (size.x / step) * (size.y / step), "the tiles cover the photo once: %d of %d points, %d twice" % [seen.size(), (size.x / step) * (size.y / step), overlaps])
	var at := Transform3D(Basis(Vector3.UP, 0.4) * Basis(Vector3.RIGHT, -0.2), Vector3(1, 1.6, 2))
	var whole := _lens_view(size, at)
	var tile := _lens_view(PhotoTool.tiles()[0].grow(PhotoTool.TILE_MARGIN).size, at)
	whole.fov = PhotoTool.FOV
	var worst := 0.0
	for rect in PhotoTool.tiles():
		PhotoTool.frame_tile(tile, PhotoTool.FOV, rect)
		for share: Vector2 in [Vector2(0.1, 0.2), Vector2(0.5, 0.5), Vector2(0.9, 0.7), Vector2(-0.02, 1.02)]:
			var px := Vector2(rect.position) + share * Vector2(rect.size)
			var p := whole.project_position(px, 7.0)
			var drawn := tile.unproject_position(p) + Vector2(rect.position - Vector2i.ONE * PhotoTool.TILE_MARGIN)
			worst = maxf(worst, drawn.distance_to(px))
	check(worst < 0.05, "each tile draws its part of the photo, margin included, where the whole lens would: %.4f px off at worst" % worst)
	whole.get_parent().queue_free()
	tile.get_parent().queue_free()


func _lens_view(size: Vector2i, at: Transform3D) -> Camera3D:
	var vp := SubViewport.new()
	vp.size = size
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var cam := Camera3D.new()
	cam.near = Rig.NEAR
	vp.add_child(cam)
	root.add_child(vp)
	cam.global_transform = at
	return cam


func _the_eyes_draw_the_black_alone_while_it_holds() -> void:
	var rig := Rig.new(terrain)
	root.add_child(rig)
	var seen := rig.head.cull_mask
	var style := Compositor.new()
	rig.head.compositor = style
	while not rig.cover(PhotoTool.PHOTO_FADE, "a photo"):
		await process_frame
	await process_frame
	check(rig.head.cull_mask == Quality.COVER_LAYER and rig.head.compositor == null and rig._fade.layers == Quality.COVER_LAYER, "while black holds, the eyes draw the black alone and no style over it")
	check(seen & Quality.COVER_LAYER and not Quality.VIEW_MASK & Quality.COVER_LAYER and not Quality.PHOTO_MASK & Quality.COVER_LAYER, "the black is the eyes' alone")
	rig.uncover()
	await process_frame
	check(rig.head.cull_mask == seen and rig.head.compositor == style, "and see what they saw once it lifts")
	rig.queue_free()


func _a_photo_is_drawn_finest_and_the_headset_as_the_ladder_allows() -> void:
	var rig := Rig.new(terrain)
	root.add_child(rig)
	var tool := PhotoTool.new(rig)
	root.add_child(tool)
	var vp := tool._photo_view(PhotoTool.PREVIEW_SIZE)
	check(PhotoTool.PHOTO_SIZE == Vector2i(3200, 2400) and vp.msaa_3d == Viewport.MSAA_8X and PhotoTool.settings().msaa == 8, "a photo is 3200x2400 at 8x MSAA: %s, %d" % [PhotoTool.PHOTO_SIZE, vp.msaa_3d])
	check(PhotoTool.settings().shadow_atlas == PhotoTool.PHOTO_SHADOWS, "and its sun draws into an atlas of its own size")
	check(vp.mesh_lod_threshold == 0.0 and vp.anisotropic_filtering_level == Viewport.ANISOTROPY_16X, "a photo draws every mesh whole and filters textures 16x")
	check(Quality.PHOTO_MASK & Quality.FULL_LAYER and not Quality.PHOTO_MASK & Quality.LADDER_LAYER and Quality.PHOTO_MASK & Quality.SELF_LAYER, "a photo sees the whole garden, not the ladder's cut of it, and the player's own avatar")
	check(rig.head.cull_mask & Quality.LADDER_LAYER and not rig.head.cull_mask & Quality.FULL_LAYER, "the headset sees the ladder's cut and not the whole")
	check(Quality.VIEW_MASK & Quality.LADDER_LAYER and not Quality.VIEW_MASK & Quality.FULL_LAYER and tool._view_viewport().msaa_3d == tool.get_viewport().msaa_3d, "a view capture is drawn as the eyes see it")
	var flora := Flora.new(terrain, Ground.new())
	root.add_child(flora)
	flora.blob_detail = Quality.ladder[-1].blob_detail
	tool.flora = flora
	var undo := tool.draw_finest()
	check(flora.blob_detail == Quality.ladder[0].blob_detail, "a photo's frame draws the finest blobs")
	undo.call()
	check(flora.blob_detail == Quality.ladder[-1].blob_detail, "and puts the headset's back after")
	check(flora.grass_mat.get_shader_parameter(&"full_layer") == Quality.FULL_LAYER and flora.flower_mat.get_shader_parameter(&"full_layer") == Quality.FULL_LAYER, "grass and flowers grow to every distance for a photo")
	var ivy: ShaderMaterial = Wall.kinds()[Wall.Part.IVY].material
	check(ivy.get_shader_parameter(&"full_layer") == Quality.FULL_LAYER, "and so does ivy")
	var parent := Node3D.new()
	root.add_child(parent)
	var look := Look.build(parent, terrain)
	var sun := look.photo_sun
	check(look.sun.layers == Quality.LADDER_LAYER and sun.layers == Quality.FULL_LAYER, "a photo is lit by its own sun, the headset by the other")
	check(sun.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS and sun.directional_shadow_max_distance >= Terrain.SIZE * sqrt(2.0), "a photo's shadows reach the garden's far corner in four splits: %.0f m" % sun.directional_shadow_max_distance)
	look.set_time(0.9)
	check(sun.global_basis.is_equal_approx(look.sun.global_basis) and sun.light_color == look.sun.light_color and sun.light_energy == look.sun.light_energy, "and it stands and shines as the sun does")
	var glade := Masonry.new(Wall.kinds())
	root.add_child(glade)
	var parts: Array[Dictionary] = []
	for k in Wall.kinds().size():
		var buf := PackedFloat32Array()
		buf.resize(Wall.kinds()[k].stride())
		Wall.kinds()[k].write(buf, 0, Transform3D(Basis(), Vector3(1, 0, 1)))
		parts.append(Masonry.split(buf, Wall.kinds()[k]))
	glade.place(1, parts)
	for k in [Wall.Part.STONE, Wall.Part.IVY]:
		var chunk: Masonry.Chunk = glade._chunks[Vector3i(0, 0, k)]
		check(chunk.full != null and chunk.full.multimesh == chunk.instance.multimesh and chunk.full.layers == Quality.FULL_LAYER and chunk.full.visibility_range_end == 0.0, "a photo draws part %d whole at every distance" % k)
		check(chunk.instance.layers == Quality.LADDER_LAYER and chunk.instance.visibility_range_end > 0.0, "the headset draws part %d as the ladder allows" % k)
	check(glade._chunks[Vector3i(0, 0, Wall.Part.STONE_SHADOW)].full == null, "what is drawn whole anyway has no second instance")
	for n in [tool, flora, parent, glade, rig]:
		n.queue_free()


func _holding_the_trigger_records_until_it_is_let_go() -> void:
	var rig := Rig.new(terrain)
	root.add_child(rig)
	var tool := PhotoTool.new(rig)
	tool.folder = "user://test-videos"
	root.add_child(tool)
	rig.right.tool = Hand.Tool.CAMERA
	await process_frame
	var effects := AudioServer.get_bus_effect_count(0)
	var shutter := ToolModels.button(rig.right.model(Hand.Tool.CAMERA))
	var saved := []
	tool.recorded.connect(func(path: String) -> void: saved.append(path))
	var key := Controls.key("tool", rig.right.tracker)
	Buttons.injected[key] = true
	await create_timer(PhotoTool.RECORD_HOLD_SECONDS * 0.3).timeout
	Buttons.injected.erase(key)
	await frames(2)
	check(tool._clip == null and saved.is_empty(), "a tap of the trigger takes a photo, not a video")
	Buttons.injected[key] = true
	await create_timer(PhotoTool.RECORD_HOLD_SECONDS * 1.5).timeout
	var heard := func(act: String) -> int: return Cues.asked.get(Cues.Act.get(act, -1), 0)
	check(tool._clip_hand == rig.right, "held, the trigger records")
	check(heard.call("VIDEO_START") == 1 and heard.call("VIDEO_STOP") == 0, "starting a video has its own cue")
	check(tool._previews[rig.right].size == PhotoTool.VIDEO_SIZE, "the camera's view grows to the video's size while recording")
	check(shutter.emission == ToolModels.RECORDING, "the shutter button glows while recording")
	await create_timer(0.5).timeout
	check(tool._clip_hand == rig.right, "and keeps recording while it is held")
	Buttons.injected.erase(key)
	await until(func() -> bool: return not saved.is_empty(), "letting go saves the video")
	check(tool._clip == null and tool._clip_hand == null, "letting go stops recording")
	check(not saved.is_empty(), "letting go saves the video")
	check(heard.call("VIDEO_STOP") == 1, "and stopping one its own, apart from starting")
	if saved.is_empty():
		return
	check(saved[0].ends_with(".avi") and FileAccess.file_exists(saved[0]), "the video is saved beside the photos: %s" % saved[0])
	check(tool._previews[rig.right].size == PhotoTool.PREVIEW_SIZE and shutter.emission == Color.BLACK, "the screen and button go back as they were")
	check(AudioServer.get_bus_effect_count(0) == effects, "the game's sound is no longer taken")
	Buttons.injected[key] = true
	await create_timer(PhotoTool.RECORD_HOLD_SECONDS * 1.5).timeout
	check(tool._clip_hand == rig.right, "a second hold records again")
	rig.right.tool = Hand.Tool.WALLS
	await until(func() -> bool: return saved.size() == 2, "a second hold's video is saved")
	Buttons.injected.erase(key)
	check(saved.size() == 2 and tool._clip == null and saved[1] != saved[0] and FileAccess.file_exists(saved[1]), "putting the camera away stops and saves the video")
	rig.right.tool = Hand.Tool.CAMERA
	await process_frame
	var shots: int = Cues.asked.get(Cues.Act.PHOTO, 0)
	tool._busy = true
	Buttons.injected[key] = true
	await create_timer(PhotoTool.RECORD_HOLD_SECONDS * 0.3).timeout
	Buttons.injected.erase(key)
	await frames(2)
	tool._busy = false
	check(Cues.asked.get(Cues.Act.PHOTO, 0) == shots, "a tap while the camera is still drawing takes no second photo")
	rig.right.tool = Hand.Tool.WALLS
	for f in saved:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	rig.queue_free()
	tool.queue_free()
