extends "res://../tests/support/suite.gd"


func _run() -> void:
	_brush_fills_its_disc()
	_painting_again_thickens()
	_a_stroke_past_one_command_lands_whole()
	_a_stroke_grows_over_frames()
	_brush_grows_with_distance()
	_tree_stands_on_its_spot()
	_full_pools_recycle_only_painted()
	_only_placed_plants_grow_under_water()
	_planted_flowers_take_their_water_form_by_depth()
	_trees_recycle_whole()
	_grass_grows_in_clumps()
	_flowers_vary_by_patch()
	_grass_thins_with_distance()
	_flowers_out_of_reach_are_not_drawn()
	_painted_grass_thins_with_distance()
	_painted_plants_are_drawn_by_the_square()
	_painted_flowers_draw_to_the_water_reach()
	_rock_holds_no_grass_or_flowers()
	_blob_detail_changes_only_what_is_drawn()
	_near_crowns_dissolve()
	_a_blob_face_looks_at_the_eye()
	_a_blob_is_drawn_where_it_stands()
	_crowns_cast_one_shade_each()
	_crowns_draw_before_masonry_and_bushes_after()
	_a_spun_plant_bumps_its_pool()
	finish()


func _crowns_draw_before_masonry_and_bushes_after() -> void:
	var flora := _tool().flora
	var masonry: int = Stones.stone(preload("res://src/stone.gdshader")).render_priority
	check(flora.foliage.material.render_priority < masonry, "a crown draws before the wall it may hide")
	check(flora.bushes.material.render_priority > masonry, "a bush draws after the wall that may hide it")


func _rng(seed: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	return r


func _brush_fills_its_disc() -> void:
	var terrain := Terrain.new()
	var c := Vector3(3, 0, -2)
	var pts := FloraLayout.brush(c, 1.5, 400, _rng(1), terrain.height_at)
	check(pts.size() == 400, "the brush places what it is asked to")
	var inner := 0
	for p in pts:
		if Vector2(p.x - c.x, p.z - c.z).length() > 1.5 + 1e-4:
			check(false, "a plant at %s is outside the brush" % p)
			return
		if absf(p.y - (terrain.height_at(p.x, p.z) - 0.02)) > 1e-4:
			check(false, "a plant at %s is not set into the ground" % p)
			return
		if Vector2(p.x - c.x, p.z - c.z).length() < 1.5 / sqrt(2.0):
			inner += 1
	check(absf(inner - 200) < 40, "spread evenly over the disc's area, %d of 400 in the inner half" % inner)


func _tool() -> FloraTool:
	var world := World.new()
	var rig := Rig.new(world.terrain)
	root.add_child(rig)
	var flora := Flora.new(world.terrain, world.marks)
	root.add_child(flora)
	root.add_child(world)
	var paths := Paths.new()
	paths.terrain = world.terrain
	paths.marks = world.marks
	root.add_child(paths)
	var t := FloraTool.new(rig, flora, paths, world)
	t.process_mode = Node.PROCESS_MODE_DISABLED
	root.add_child(t)
	world.attach(null, flora, paths, null)
	return t


func _a_stroke_grows_over_frames() -> void:
	var t := _tool()
	var b := t.brushes[0]
	b.hand.tool = Hand.Tool.GRASS
	for i in 60:
		t.paint(b, t.world.terrain.ground(20, 20), 3.0, 1.0 / 60.0)
	var ghost := b.stroke.filter(func(p: Variant) -> bool: return p != null)
	var before := t.flora.grass.size()
	t.end_stroke(b)
	var group: int = t.world.seq
	check(t.flora.growing() and t.flora.grass.size() == before, "a committed stroke grows nothing in the frame it lands in")
	t.flora.grow_more(Budget.GROW_PLANTS)
	var grown := t.flora.grass.size() - before
	check(grown > 0 and grown <= Budget.GROW_PLANTS and grown < ghost.size(), "a frame grows at most %d of its %d plants: %d" % [Budget.GROW_PLANTS, ghost.size(), grown])
	check(ghost.all(func(p: Flora.Plant) -> bool: return p.shown()), "its ghost stands until it has grown")
	t.world.submit({"op": "plant", "kind": "tree", "seed": 1, "at": t.world.terrain.ground(26, 20)})
	check(t.flora.growing(), "a tree planted meanwhile leaves it growing")
	t.world.submit({"op": "show", "plants": {group: PackedInt32Array([0])}, "on": false})
	check(not t.flora.growing() and t.flora.grass.size() - before == ghost.size(), "a command on its plants grows it all first, %d of %d" % [t.flora.grass.size() - before, ghost.size()])
	check(not t.flora.groups[group][0].shown(), "and then applies to them")
	check(ghost.all(func(p: Flora.Plant) -> bool: return not p.shown()), "and then its ghost goes")
	var looks := func(p: Flora.Plant) -> Array: return [p.anchor, p.xform, p.pool._colors[p.slot]]
	var grown_looks: Array = t.flora.groups[group].filter(func(p: Variant) -> bool: return p != null).map(looks)
	check(grown_looks == ghost.map(looks), "the stroke grows the plants its ghost showed, as it showed them")


func _painting_again_thickens() -> void:
	var t := _tool()
	var at := Vector3(2, t.world.terrain.height_at(2, 2), 2)
	var b := t.brushes[0]
	b.hand.tool = Hand.Tool.FLOWERS
	for i in 60:
		t.paint(b, at, 1.0, 1.0 / 60.0)
	var once := t.flora.ghost_flowers.size()
	for i in 60:
		t.paint(b, at, 1.0, 1.0 / 60.0)
	check(once > 0, "a second of painting adds flowers")
	check(absf(t.flora.ghost_flowers.size() - 2 * once) <= 1, "a second pass doubles them, %d then %d" % [once, t.flora.ghost_flowers.size()])
	check(t.flora.ghost_grass.size() == 0, "the flower brush leaves the grass alone")
	var painted := t.flora.ghost_flowers.size()
	t.end_stroke(b)
	t.flora.grow_now()
	check(t.flora.flowers.size() - t.flora.flowers.kept == painted, "letting go grows the stroke in the garden, %d of %d" % [t.flora.flowers.size() - t.flora.flowers.kept, painted])
	check(t.flora.ghost_flowers.size() == 0, "and clears its ghost, %d left" % t.flora.ghost_flowers.size())
	b.hand.tool = Hand.Tool.GRASS
	t.paint(b, at, 1.0, 1.0)
	check(t.flora.ghost_grass.size() > once, "the grass brush paints grass, denser than flowers")


func _a_stroke_past_one_command_lands_whole() -> void:
	var t := _tool()
	var b := t.brushes[0]
	b.hand.tool = Hand.Tool.GRASS
	var before := t.flora.grass.size()
	for i in 360:
		t.paint(b, t.world.terrain.ground(-20, 20), FloraTool.MAX_RADIUS, 1.0 / 60.0)
	var painted := t.flora.ghost_grass.size()
	t.end_stroke(b)
	t.flora.grow_now()
	check(painted > Commands.MAX_STROKE and t.flora.grass.size() - before == painted, "a hold painting more than one command takes grows it all, %d of %d" % [t.flora.grass.size() - before, painted])


func _brush_grows_with_distance() -> void:
	var hand := Vector3(0, 1.2, 0)
	var near := FloraTool.brush_radius(hand, Vector3(0, 0, -2))
	var far := FloraTool.brush_radius(hand, Vector3(0, 0, -12))
	check(far > near * 1.5, "pointing farther paints wider, %.2f to %.2f" % [near, far])
	check(FloraTool.brush_radius(hand, Vector3(0, 0, -200)) == FloraTool.MAX_RADIUS, "the brush has a cap")


func _tree_stands_on_its_spot() -> void:
	var at := Vector3(4, Terrain.new().height_at(4, -3), -3)
	var tree := FloraLayout.tree(at, 3)
	var trunk: Transform3D = tree.trunk
	check(Vector2(trunk.origin.x - at.x, trunk.origin.z - at.z).length() < 1e-4, "the trunk stands where the hand pointed")
	check(trunk.origin.y - trunk.basis.y.length() * 0.5 < at.y, "the trunk's foot is in the ground")
	check(tree.blobs.size() == FloraLayout.BLOBS, "a fixed number of foliage blobs")
	for b in tree.blobs:
		if b[0].origin.y < at.y + 1.5:
			check(false, "foliage hangs below the crown")
			return


func _full_pools_recycle_only_painted() -> void:
	var t := _tool()
	var pool := t.flora.flowers
	var rng := _rng(4)
	var spots := []
	for i in 100:
		spots.append(Vector3(rng.randf_range(-30, 30), 0, rng.randf_range(-30, 30)))
		t.flora.add_flower(spots[-1], rng)
	t.flora.keep()
	var slots := {}
	for i in pool.capacity + 10:
		t.flora.add_flower(Vector3.ZERO, rng)
		slots[pool.last] = true
	check(pool.size() == 100 + pool.capacity, "a full pool draws all it holds")
	check(slots.keys().min() == 100, "overpainting recycles painted flowers, never the meadow's own")
	check(slots.size() == pool.capacity, "and every painted slot in turn")
	var meadow := 0
	var boxes := []
	for mmi: MultiMeshInstance3D in t.flora.get_children():
		if mmi.multimesh.mesh == pool.kept_mesh:
			meadow += mmi.multimesh.instance_count
			boxes.append(mmi.multimesh.custom_aabb)
	check(meadow == 100, "the meadow's own flowers are baked into cells: %d" % meadow)
	var own := pool.plants[0]
	own.set_shown(false)
	check(not own.shown(), "a meadow flower can be taken out of its cell")
	own.set_shown(true)
	check(own.shown(), "and put back")
	check(boxes.size() > 4, "spread over cells the camera can cull: %d" % boxes.size())
	for p: Vector3 in spots:
		check(boxes.any(func(b: AABB) -> bool: return b.has_point(Vector3(p.x, t.world.terrain.height_at(p.x, p.z) + 0.1, p.z))), "a meadow flower at %s lies in a cell's box" % p)


func _only_placed_plants_grow_under_water() -> void:
	var t := _tool()
	var rng := _rng(9)
	for i in 50:
		t.flora.add_grass(Vector3(rng.randf_range(-30, 30), 0, rng.randf_range(-30, 30)), rng)
		t.flora.add_flower(Vector3(rng.randf_range(-30, 30), 0, rng.randf_range(-30, 30)), rng)
	t.flora.keep()
	for i in 50:
		t.flora.add_grass(Vector3(rng.randf_range(-30, 30), 0, rng.randf_range(-30, 30)), rng)
		t.flora.add_flower(Vector3(rng.randf_range(-30, 30), 0, rng.randf_range(-30, 30)), rng)
	var placed := []
	for pool: Flora.Pool in [t.flora.grass, t.flora.ghost_grass, t.flora.flowers, t.flora.ghost_flowers]:
		placed.append_array(pool.patches())
		for p: Flora.Patch in pool._patches.values():
			if p.few_mmi != null:
				placed.append(p.few_mmi)
	var cells := 0
	for mmi: MultiMeshInstance3D in t.flora.get_children():
		if mmi.material_override not in [t.flora.grass_mat, t.flora.flower_mat]:
			continue
		var flag: Variant = mmi.get_instance_shader_parameter(&"planted")
		if mmi in placed:
			check(flag == 1.0, "placed grass and flowers draw as planted")
		else:
			cells += 1
			check(flag == null or flag == 0.0, "the meadow's own grass and flowers draw as meadow")
	check(cells > 1, "the meadow's plants are baked into cells: %d" % cells)
	check(placed.size() > 2, "and painted ones drawn by the square: %d" % placed.size())


func _planted_flowers_take_their_water_form_by_depth() -> void:
	var t := _tool()
	var terrain := t.world.terrain
	var code := (load("res://src/plant.gdshaderinc") as ShaderInclude).code
	var pick := RegEx.create_from_string("float water_form\\(float (\\w+), float (\\w+)\\) {\\s*return ([^;]+);\\s*}").search(code)
	var lily_depth := RegEx.create_from_string("uniform float lily_depth = ([0-9.]+);").search(code)
	check(pick != null and lily_depth != null, "the flower shader picks its water form in one expression")
	if pick == null or lily_depth == null:
		return
	var form := Expression.new()
	check(form.parse(pick.get_string(3), [pick.get_string(1), pick.get_string(2), "lily_depth"]) == OK, "the pick parses")
	terrain.dry_water()
	var spots := {Vector2i(60, 60): 0.15, Vector2i(70, 60): 0.8, Vector2i(80, 60): Terrain.DRY}
	var levels := terrain.water_levels()
	var wet := PackedInt32Array()
	for g: Vector2i in spots:
		if spots[g] != Terrain.DRY:
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					var k := (g.y + dz) * Terrain.VERTS + g.x + dx
					levels[k] = terrain._heights[k] + spots[g]
					wet.append(k)
	terrain.set_water(levels, Terrain.depth_image(levels, terrain.read(Terrain.ALL), wet))
	var forms := []
	for g: Vector2i in spots:
		var p := Vector3(g.x * Terrain.STEP - Terrain.SIZE * 0.5, 0, g.y * Terrain.STEP - Terrain.SIZE * 0.5)
		var plant := t.flora.add_flower(Vector3(p.x, terrain.height_at(p.x, p.z) - 0.02, p.z), _rng(3))
		var root := plant.xform.origin
		var depth := terrain._water_image.get_pixelv(Vector2i(roundi((root.x + Terrain.SIZE * 0.5) / Terrain.STEP), roundi((root.z + Terrain.SIZE * 0.5) / Terrain.STEP))).r
		var planted: Variant = plant.pool._patch_of[plant.slot - plant.pool.kept].mmi.get_instance_shader_parameter(&"planted")
		forms.append(form.execute([planted, depth, lily_depth.get_string(1).to_float()], self))
	check(forms == [1.0, 2.0, 0.0], "a flower planted in the shallows is an iris, in deep water a lily, on land a flower: %s" % [forms])
	terrain.dry_water()


func planted_water(placed: float, depth: float) -> float:
	var code := (load("res://src/water.gdshaderinc") as ShaderInclude).code
	var pick := RegEx.create_from_string("float planted_water\\(float (\\w+), float (\\w+)\\) {\\s*return ([^;]+);\\s*}").search(code)
	var wet := Expression.new()
	wet.parse(pick.get_string(3), [pick.get_string(1), pick.get_string(2), "DROWNS"])
	return float(wet.execute([placed, depth, Water.DROWNS], self))


func step(edge: float, x: float) -> float:
	return 0.0 if x < edge else 1.0


func _trees_recycle_whole() -> void:
	var t := _tool()
	var rng := _rng(5)
	for i in Meadow.TREES:
		t.flora.add_tree(Vector3.ZERO, rng.randi())
	for i in Meadow.BUSHES:
		t.flora.add_bush(Vector3.ZERO, rng)
	t.flora.keep()
	var trunks := t.flora.trunks
	var foliage := t.flora.foliage
	for i in Flora.PLACED_TREES * 2 + 3:
		t.flora.add_tree(Vector3.ZERO, rng.randi())
		var tree := trunks.last - trunks.kept
		var blob := foliage.last - foliage.kept
		if blob != (tree + 1) * FloraLayout.BLOBS - 1:
			check(false, "placed tree %d: trunk slot %d but its last blob in slot %d" % [i, tree, blob])
			return


func _grass_grows_in_clumps() -> void:
	var rng := _rng(6)
	var c := FloraLayout.clump(Vector3(5.3, 0, -2.1), FloraLayout.GRASS_CLUMP)
	var sizes := []
	for i in 40:
		var far := Vector3(rng.randf_range(-20, 20), 0, rng.randf_range(-20, 20))
		var middle := FloraLayout.clump(far, FloraLayout.GRASS_CLUMP)
		var drawn := FloraLayout.gathered(far, FloraLayout.GRASS_CLUMP, FloraLayout.GRASS_GATHER, func(_x: float, _z: float) -> float: return 0.0)
		check(Vector2(drawn.x, drawn.z).distance_to(Vector2(middle.x, middle.z)) < 0.5 * Vector2(far.x, far.z).distance_to(Vector2(middle.x, middle.z)), "what is gathered draws in to its tussock")
		var a := rng.randf() * TAU
		var p := Vector3(c.x + cos(a) * 0.05, 0, c.z + sin(a) * 0.05)
		check(FloraLayout.clump(p, FloraLayout.GRASS_CLUMP) == c, "points beside a clump's centre belong to it")
		sizes.append(FloraLayout.grass(p, c, rng).basis.y.y)
	var spread: float = sizes.max() / sizes.min()
	check(spread < 1.8, "a clump's blades share a height, spread %.2f" % spread)
	var across := []
	for i in 40:
		var o := FloraLayout.clump(Vector3(i * 1.3, 0, i * 0.7), FloraLayout.GRASS_CLUMP)
		across.append(FloraLayout.grass(o, o, rng).basis.y.y)
	check(across.max() / across.min() > spread * 1.2, "clumps differ in height more than blades within one, %.2f against %.2f" % [across.max() / across.min(), spread])
	var lean := FloraLayout.grass(c + Vector3(0.05, 0, 0), c, rng).basis.y
	check(lean.x > 0.0 and absf(lean.z) < 1e-4, "blades lean away from their clump's centre")


func _flowers_vary_by_patch() -> void:
	var rng := _rng(3)
	var kinds := 0
	for stroke in 20:
		var colours := {}
		for p in FloraLayout.brush(Vector3(rng.randf_range(-20, 20), 0, rng.randf_range(-20, 20)), 1.2, 150, rng, Terrain.new().height_at):
			colours[FloraLayout.flower_color(p)] = true
		kinds += colours.size()
	check(kinds > 20 and kinds < 50, "a stroke paints one drift, its edge meeting the next: %.1f colours on average" % (kinds / 20.0))
	var pts := FloraLayout.brush(Vector3(-2, 0, 3), 2.0, 600, _rng(9), Terrain.new().height_at)
	var same := 0
	var near := 0
	for i in pts.size():
		var c := FloraLayout.flower_color(pts[i])
		for j in range(i + 1, pts.size()):
			if Vector2(pts[i].x - pts[j].x, pts[i].z - pts[j].z).length() < 0.15:
				near += 1
				same += int(FloraLayout.flower_color(pts[j]) == c)
	check(same > near * 0.85, "neighbouring flowers mostly share a colour, %d of %d" % [same, near])


func _grass_thins_with_distance() -> void:
	var flora := Flora.new(Terrain.new(), Ground.new())
	root.add_child(flora)
	var g := flora.grass
	check(g.sparse_from < flora.grass_reach, "grass turns sparse before its reach")
	var rng := _rng(7)
	var near := Vector3(2, 0, 0)
	var mid := g.sparse_from + g.cell * 2.0
	var survivor := Vector3(mid, 0, 0.5)
	while FloraLayout.thin_rank(survivor) >= g.survivors:
		survivor.z += 0.01
	var thinned := Vector3(mid, 0, 0.5)
	while FloraLayout.thin_rank(thinned) < g.survivors:
		thinned.z += 0.01
	var far := Vector3(flora.grass_reach + g.cell * 1.5, 0, 0)
	for p in [near, survivor, thinned, far]:
		flora.add_grass(p, rng)
	flora.keep()
	g.cull(Vector3.ZERO, flora.grass_reach)
	var whole := []
	var few := []
	for mmi: MultiMeshInstance3D in flora.get_children():
		if mmi in g.patches() + flora.ghost_grass.patches() or not mmi.visible or not mmi.layers & Quality.VIEW_MASK:
			continue
		var at := mmi.multimesh.custom_aabb.get_center()
		if mmi in g._sparse_cells:
			few.append([at.x, mmi.multimesh.instance_count])
		elif mmi.multimesh.mesh == g.mesh:
			whole.append(at.x)
	check(whole.size() == 1 and absf(whole[0] - near.x) < 1.0, "only the near cell draws every clump: %s" % [whole])
	check(few.size() == 1 and absf(few[0][0] - mid) < 1.0 and few[0][1] == 1, "the cell past sparse_from draws its survivor alone: %s" % [few])
	var photo := []
	for mmi: MultiMeshInstance3D in flora.get_children():
		if mmi not in g.patches() + flora.ghost_grass.patches() and mmi.multimesh.mesh == g.mesh and mmi.visible and mmi.layers & Quality.PHOTO_MASK:
			photo.append(mmi not in g._sparse_cells)
	check(photo.size() == 3 and not photo.has(false), "a photo draws every cell with every clump: %s" % [photo])
	# A dummy renderer keeps no instance transforms, so where taking a plant out writes is checked instead.
	check(g._cell_of[1] == g._cell_of[2] and g._index_in_cell[1] != g._index_in_cell[2], "each clump of a cell has its own place in it")
	check(g._sparse_cell_of[1] != null and g._sparse_cell_of[2] == null, "and a survivor its place in the sparse cell too")
	flora.queue_free()


func _painted_grass_thins_with_distance() -> void:
	var flora := Flora.new(Terrain.new(), Ground.new())
	root.add_child(flora)
	flora.keep()
	var g := flora.grass
	var rng := _rng(14)
	var mid := Vector3(g.sparse_from + g.cell * 1.5, 0, 0.5)
	for i in 200:
		flora.add_grass(mid + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)), rng)
	var p: Flora.Patch = g._patch_of[0]
	var ranked := func(patch: Flora.Patch) -> Array:
		return Array(patch.slots).map(func(i: int) -> bool: return g._colors[i].a < g.survivors)
	var survivors: int = ranked.call(p).count(true)
	check(survivors > 0 and survivors < 200, "some painted clumps survive: %d" % survivors)
	check(p.survivors == survivors and not ranked.call(p).slice(0, survivors).has(false), "a patch keeps its survivors first")
	g.cull(Vector3.ZERO, flora.grass_reach)
	check(p.few_mmi.visible and p.few_mmi.layers & Quality.VIEW_MASK, "a patch past sparse_from draws its survivors")
	check(p.few.visible_instance_count == survivors, "and them alone: %d" % p.few.visible_instance_count)
	check(not p.mmi.layers & Quality.VIEW_MASK and p.mmi.layers & Quality.PHOTO_MASK, "its every clump only for a photo")
	check(not p.few_mmi.layers & Quality.PHOTO_MASK, "which does not draw the survivors twice")
	for j in range(0, 200, 3):
		g.place(g.kept + j, Transform3D(Basis.IDENTITY, mid + Vector3(g.cell, 0, 0)))
	var q: Flora.Patch = g._patch_of[0]
	for patch: Flora.Patch in [p, q]:
		var left: Array = ranked.call(patch)
		check(patch.survivors == left.count(true) and not left.slice(0, patch.survivors).has(false), "moving clumps out keeps each patch's survivors first")
		check(patch.few.visible_instance_count == patch.survivors, "and draws them all")
		for k in patch.slots.size():
			check(g._index_in_patch[patch.slots[k] - g.kept] == k, "each clump knows its place")
			if g._index_in_patch[patch.slots[k] - g.kept] != k:
				break
	g.cull(Vector3(mid.x, 0, 0), flora.grass_reach)
	check(not p.few_mmi.visible and p.mmi.layers & Quality.VIEW_MASK, "near, a patch draws every clump")
	g.reset()
	check(p.survivors == 0 and p.few.visible_instance_count == 0, "reset empties the survivors too")
	flora.queue_free()


func _flowers_out_of_reach_are_not_drawn() -> void:
	var flora := Flora.new(Terrain.new(), Ground.new())
	root.add_child(flora)
	var eye := Camera3D.new()
	root.add_child(eye)
	eye.make_current()
	check(flora.flower_mat.get_shader_parameter(&"draw_reach") == minf(flora.flower_reach, Flora.FLOWER_NEAR), "the flowers' shader is told their reach")
	var rng := _rng(8)
	flora.add_flower(Vector3(5, 0, 0), rng)
	flora.add_flower(Vector3(5 + flora.flowers.cell * 3, 0, 0), rng)
	flora.keep()
	flora.flower_reach = 10.0
	check(flora.flower_mat.get_shader_parameter(&"draw_reach") == 10.0, "and each new reach")
	flora._process(0.0)
	var shown := []
	for mmi: MultiMeshInstance3D in flora.get_children():
		if mmi.multimesh.mesh == flora.flowers.kept_mesh and mmi.multimesh.instance_count == 1:
			shown.append(mmi.visible and mmi.layers & Quality.VIEW_MASK != 0)
	check(shown.count(true) == 1 and shown.count(false) == 1, "of two meadow flowers, the one beyond reach is not drawn: %s" % [shown])
	eye.queue_free()
	flora.queue_free()


func _blob_detail_changes_only_what_is_drawn() -> void:
	var flora := Flora.new(Terrain.new(), Ground.new())
	root.add_child(flora)
	flora.add_tree(Vector3.ZERO, 9)
	flora.keep()
	flora.add_tree(Vector3(20, 0, 0), 10)
	var made := flora.foliage.mesh
	var foliage: Array[MultiMesh] = []
	var fine := flora.foliage.drawn
	for mmi: MultiMeshInstance3D in flora.get_children():
		if mmi.multimesh.mesh == fine and mmi != flora.near_leaves:
			foliage.append(mmi.multimesh)
	check(foliage.size() >= 2, "the meadow's cell and the planted pool both draw foliage: %d" % foliage.size())
	flora.blob_detail = Quality.ladder[-1].blob_detail
	var coarse := flora.foliage.drawn
	check(coarse.surface_get_array_len(0) < fine.surface_get_array_len(0), "the bottom step draws coarser blobs")
	check(foliage.all(func(m: MultiMesh) -> bool: return m.mesh == coarse), "in every cell")
	check(flora.foliage.mesh == made, "birds still find crowns on the blobs as made")
	flora.blob_detail = Quality.ladder[0].blob_detail
	check(flora.foliage.drawn == fine and foliage.all(func(m: MultiMesh) -> bool: return m.mesh == fine), "and full quality draws them as made again")
	flora.queue_free()


func _near_crowns_dissolve() -> void:
	var flora := Flora.new(Terrain.new(), Ground.new())
	root.add_child(flora)
	var near := flora.add_tree(Vector3.ZERO, 9)
	flora.keep()
	flora.add_tree(Vector3(60, 0, 0), 10)
	check(not flora.near_leaves.visible and flora.foliage.material.shader == Flora.LEAF, "at full detail every crown dissolves")
	flora.blob_detail = Quality.ladder[-1].blob_detail
	check(flora.near_leaves.visible and flora.foliage.material.shader == Flora.LEAF_SOLID, "at the bottom step only near ones do")
	var mm := flora.near_leaves.multimesh
	check(mm.mesh.surface_get_array_len(0) > flora.foliage.drawn.surface_get_array_len(0), "on finer blobs")
	var fine := _rim(mm.mesh)
	check(fine.size() == Meshes.RIM and fine == _rim(flora.foliage.drawn), "and keep the outline of the coarser ones they give way to")
	flora._choose_near(Vector3(1, 1.6, 0))
	check(mm.visible_instance_count == FloraLayout.BLOBS and flora.foliage.material.get_shader_parameter(&"dissolving").w == Flora.DISSOLVE_M, "the near tree's blobs, and the pool leaves out as many: %d" % mm.visible_instance_count)
	flora._choose_near(Vector3(0, 30, 0))
	check(mm.visible_instance_count == 0, "none from high over it")
	flora._choose_near(Vector3(30, 1.6, 0))
	check(mm.visible_instance_count == 0, "none from between the two")
	flora._choose_near(Vector3(60, 1.6, 0))
	check(mm.visible_instance_count == FloraLayout.BLOBS, "the planted one's beside it")
	flora._choose_near(Vector3(0, 1.6, 0))
	for p in near:
		p.set_shown(false)
	flora._choose_near(Vector3(0, 1.6, 0))
	check(mm.visible_instance_count == 0, "a tree taken away goes at once, the eye at rest")
	for p in near:
		p.set_shown(true)
	flora._choose_near(Vector3(0, 1.6, 0))
	check(mm.visible_instance_count == FloraLayout.BLOBS, "and comes back so")
	flora.queue_free()


## Where a crown's rim stands, and how far over the blob's edge.
func _rim(crown: Mesh) -> Array:
	var a := crown.surface_get_arrays(0)
	var at: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var tips: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	return range(at.size()).filter(func(i: int) -> bool: return at[i].length() > 0.999).map(func(i: int) -> Vector3: return Vector3(at[i].x, at[i].y, tips[i].x))


## Triangles of a blob face's disc, seen from the eye's side, all wind alike and cover it once.
func _a_blob_face_looks_at_the_eye() -> void:
	for rings: Array in Flora.BLOB_RINGS.values():
		var a := Meshes.blob_face(rings).surface_get_arrays(0)
		var at: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var covered := 0.0
		var against := 0
		for t in range(0, idx.size(), 3):
			var twice := (at[idx[t + 1]] - at[idx[t]]).cross(at[idx[t + 2]] - at[idx[t]])
			against += int(twice >= 0.0)
			covered -= twice * 0.5
		check(against == 0 and absf(covered - PI) < 0.06, "%d points: %d triangles turned away, %.3f of a disc's 3.142 covered" % [at.size(), against, covered])


## Birds stand on, and beams strike, the same blob the shader draws.
func _a_blob_is_drawn_where_it_stands() -> void:
	var code := (load("res://src/plant.gdshaderinc") as ShaderInclude).code
	var out_by := RegEx.create_from_string("float blob_out\\(vec3 way\\) {\\s*return ([^;]+);").search(code)
	var mean_of := RegEx.create_from_string("const float BLOB_OUT = ([0-9.]+);").search(code)
	check(out_by != null and mean_of != null, "the leaf shader says how far out a blob stands in one expression")
	if out_by == null or mean_of == null:
		return
	var drawn := Expression.new()
	check(drawn.parse(out_by.get_string(1), ["way", "BLOB_OUT"]) == OK, "which parses")
	var mean := mean_of.get_string(1).to_float()
	check(mean == Meshes.BLOB_OUT, "about as far out as Meshes' own, %.2f" % mean)
	for way: Vector3 in Meshes.icosphere(1)[Mesh.ARRAY_VERTEX]:
		var out: float = drawn.execute([way, mean])
		if not is_equal_approx(out, Meshes.blob_out(way)):
			check(false, "toward %s a blob is drawn %.3f out and stands %.3f" % [way, out, Meshes.blob_out(way)])
			return


func _crowns_cast_one_shade_each() -> void:
	var flora := Flora.new(Terrain.new(), Ground.new())
	root.add_child(flora)
	var tree := flora.add_tree(Vector3.ZERO, 9)
	var laid: Array[PackedVector4Array] = []
	flora.crowned.connect(func(crowns: PackedVector4Array) -> void: laid.append(crowns))
	flora.add_bush(Vector3(6, 0, 0), _rng(11))
	flora._shade_crowns()
	check(flora.crown_shade.visible_instance_count == 2, "one shade blob for the tree and one for the bush: %d" % flora.crown_shade.visible_instance_count)
	var centre := flora.shade_of(tree).origin
	var lowest := INF
	for b in tree.slice(1):
		lowest = minf(lowest, b.xform.origin.y)
	check(Vector2(centre.x, centre.z).length() < 2.0 and centre.y > lowest - 1.0, "the tree's shade blob sits in its crown, at %s" % centre)
	for mmi: MultiMeshInstance3D in flora.get_children():
		if mmi.multimesh.mesh == flora.foliage.drawn:
			check(mmi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "foliage blobs cast no shade of their own")
		elif mmi.multimesh == flora.crown_shade:
			check(mmi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "the shade blobs are never drawn, only cast")
	for p in tree:
		p.draw(false)
	flora._shade_crowns()
	check(flora.crown_shade.visible_instance_count == 1, "a tree a tool shows taken casts no shade")
	for p in tree:
		p.draw(true)
	flora._shade_crowns()
	check(flora.crown_shade.visible_instance_count == 2, "and casts it again when shown back")
	var stood := laid[-1][0]
	flora.move(tree[0], Vector3(-4, 0, 0))
	check(laid[-1].size() == 2 and is_equal_approx(laid[-1][0].x, stood.x - 4.0), "a moved tree's laid shade goes with it")
	flora._bare = true
	flora._lay_shades()
	check(laid[-1].size() == 1, "a broadleaf bare for the winter lays none")
	flora.queue_free()


func _painted_plants_are_drawn_by_the_square() -> void:
	var flora := Flora.new(Terrain.new(), Ground.new())
	root.add_child(flora)
	flora.keep()
	var rng := _rng(12)
	var near := Vector3(2, 0, 2)
	var far := Vector3(flora.grass_reach + 48, 0, 2)
	for pool_add: Callable in [flora.add_grass, flora.add_flower]:
		for i in 100:
			pool_add.call(near + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)), rng)
			pool_add.call(far + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)), rng)
	for pool: Flora.Pool in [flora.grass, flora.flowers]:
		var patches := pool.patches()
		check(patches.size() == 2, "a pool paints into a patch a square: %d" % patches.size())
		check(patches.all(func(m: MultiMeshInstance3D) -> bool: return m.multimesh.visible_instance_count == 100 and m.multimesh.instance_count >= 100), "each drawing the plants standing in it")
		for m in patches:
			var box := m.multimesh.custom_aabb
			check(not box.has_point(Vector3(near.x + 4.5, box.get_center().y, near.z + 4.5)), "a box around its plants, not their whole square: %s" % box)
			check(box.size.x < pool.cell * 2 and (box.has_point(Vector3(near.x, box.get_center().y, near.z)) or box.has_point(Vector3(far.x, box.get_center().y, far.z))), "in a box around its square the camera can cull: %s" % box)
		pool.cull(Vector3.ZERO, flora.grass_reach)
		var drawn := patches.map(func(m: MultiMeshInstance3D) -> bool: return m.layers & Quality.VIEW_MASK != 0)
		var photo := patches.all(func(m: MultiMeshInstance3D) -> bool: return m.layers & Quality.PHOTO_MASK != 0)
		check(drawn.count(true) == 1 and photo, "the patch past reach is not drawn but stays for a photo: %s" % [drawn])
		for m in patches:
			m.layers = 7
		pool.cull(Vector3.ZERO, flora.grass_reach)
		check(patches.all(func(m: MultiMeshInstance3D) -> bool: return m.layers == 7), "culling again from the same eye writes no layers")
		var first: Flora.Plant = pool.plants[pool.kept]
		var moved: Flora.Plant = pool.plants[pool.kept + 2]
		pool.shift(moved, far - near, Color())
		check(pool._patch_of[2] != pool._patch_of[0], "a plant moved to another square moves to its patch")
		pool.reset()
		check(pool.patches().all(func(m: MultiMeshInstance3D) -> bool: return m.multimesh.visible_instance_count == 0), "reset empties every patch")
		check(pool.patches().all(func(m: MultiMeshInstance3D) -> bool: return not m.visible), "and an empty patch is not drawn at all")
		for i in pool.capacity + 3:
			pool.add(Transform3D(Basis.IDENTITY, near), Color.RED, near)
		var counts := pool.patches().map(func(m: MultiMeshInstance3D) -> int: return m.multimesh.visible_instance_count)
		check(counts.reduce(func(a: int, b: int) -> int: return a + b) == pool.capacity, "a full pool recycles slots without losing an instance: %s" % [counts])
		for j in pool.capacity:
			var p: Flora.Patch = pool._patch_of[j]
			check(p.slots[pool._index_in_patch[j]] == pool.kept + j, "and each slot knows its place in its patch")
			if p.slots[pool._index_in_patch[j]] != pool.kept + j:
				break
		check(not first.current(), "a recycled slot's plant has moved on")
	flora.queue_free()


func _painted_flowers_draw_to_the_water_reach() -> void:
	var terrain := Terrain.new()
	var flora := Flora.new(terrain, Ground.new())
	root.add_child(flora)
	var eye := Camera3D.new()
	root.add_child(eye)
	eye.make_current()
	flora.keep()
	check(flora.flower_reach > Flora.FLOWER_NEAR + flora.flowers.cell * 2.0, "the top step's flower reach lies well past the land flowers'")
	var out := Flora.FLOWER_NEAR + flora.flowers.cell * 1.5
	var pond := Vector3(out, 0, 0.5)
	var g := Terrain.grid_point(pond.x, pond.z)
	terrain.dry_water()
	var levels := terrain.water_levels()
	var wet := PackedInt32Array()
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var k := (g.y + dz) * Terrain.VERTS + g.x + dx
			levels[k] = terrain.height_at(Terrain.grid_xz(Vector2i(g.x + dx, g.y + dz)).x, Terrain.grid_xz(Vector2i(g.x + dx, g.y + dz)).y) + 0.5
			wet.append(k)
	terrain.set_water(levels, Terrain.depth_image(levels, terrain.read(Terrain.ALL), wet))
	var plants: Array[Flora.Plant] = []
	for p: Vector3 in [pond, Vector3(-out, 0, 0.5), Vector3(0.5, 0, out)]:
		plants.append(flora.add_flower(Vector3(p.x, terrain.height_at(p.x, p.z) - 0.02, p.z), _rng(13)))
	var drawn := func() -> Array:
		flora._process(0.0)
		return plants.map(func(p: Flora.Plant) -> bool: return flora.flowers._patch_of[p.slot - flora.flowers.kept].mmi.layers & Quality.VIEW_MASK != 0)
	var photo := func() -> bool:
		return flora.flowers.patches().all(func(m: MultiMeshInstance3D) -> bool: return m.layers & Quality.PHOTO_MASK != 0)
	var seen: Array = drawn.call()
	check(seen == [true, false, false] and photo.call(), "past the land flowers' reach a painted water plant is drawn, a land flower only for a photo: %s" % [seen])
	flora.flowers.shift(plants[2], pond + Vector3(0.3, 0, 0.3) - plants[2].anchor, flora.flowers._customs[plants[2].slot])
	seen = drawn.call()
	check(seen == [true, false, true], "a land flower moved into the pond is drawn as one: %s" % [seen])
	terrain.dry_water()
	flora.rewet(Rect2(pond.x - 4, pond.z - 4, 8, 8))
	seen = drawn.call()
	check(seen == [false, false, false], "and once the pond there is gone, none is: %s" % [seen])
	eye.queue_free()
	flora.queue_free()


func _rock_holds_no_grass_or_flowers() -> void:
	var terrain := Terrain.new()
	var flora := Flora.new(terrain, Ground.new())
	root.add_child(flora)
	var rng := _rng(93)
	var cells := Rect2i(Terrain.grid_point(10, 10), Vector2i(8, 8))
	var at := Terrain.grid_xz(cells.get_center())
	var spot := Vector3(at.x, 0, at.y)
	var was := terrain.read(cells)
	var cliff := was.duplicate()
	for j in cells.size.y:
		for i in cells.size.x:
			cliff[j * cells.size.x + i] += i * 1.5
	var grass := flora.add_grass(spot, rng)
	check(not grass.rock, "grass stands on the meadow")
	var rock := terrain.write(cells, cliff)
	check(terrain.rock_at(at.x, at.y), "ground rising 1.5 m a metre is rock, %.2f steep" % terrain.steep_at(at.x, at.y))
	flora.rerock(rock)
	check(grass.rock, "ground pulled into a cliff takes the grass on it")
	var flower := flora.add_flower(spot, rng)
	check(flower.rock, "a flower painted on rock does not stand")
	flora.rerock(terrain.write(cells, was))
	check(not grass.rock and not flower.rock, "both come back as the ground is laid gentle again")
	check(not terrain.write(cells, was).has_area(), "gentle ground written gentle turned nowhere")
	var edge := was.duplicate()
	for j in cells.size.y:
		edge[j * cells.size.x + cells.size.x - 1] += 6.0
	var held := terrain.write(cells, edge)
	var around := Terrain.world_rect(cells).grow(Terrain.STEP * 3.0)
	var missed := 0
	for j in 200:
		for i in 200:
			var q := around.position + around.size * Vector2(i, j) / 200.0
			missed += int(terrain.rock_at(q.x, q.y) and not held.has_point(q))
	check(missed == 0, "all the rock round a cliff's edge is in the ground returned")
	flora.rerock(terrain.write(cells, was))
	terrain.install()
	flora.rerock(terrain.write(cells, cliff))
	check(grass.rock, "a cliff takes the grass again")
	flora.rerock(terrain.write(Terrain.ALL, terrain.first_heights))
	check(not grass.rock, "the first ground laid whole brings it back")
	flora.queue_free()


func _a_spun_plant_bumps_its_pool() -> void:
	var terrain := Terrain.new()
	var flora := Flora.new(terrain, Ground.new())
	root.add_child(flora)
	var p := flora.add_flower(Vector3(1.0, terrain.height_at(1.0, 1.0), 1.0), _rng(5))
	var before := flora.flowers.anchored
	flora.flowers.spin(p, Vector3.ZERO, 0.5)
	check(flora.flowers.anchored != before, "spinning a plant bumps its pool's anchored, which butterflies cache against")
	flora.queue_free()
