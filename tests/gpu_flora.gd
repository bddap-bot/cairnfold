extends "res://../tests/support/suite.gd"

## The headless dummy renderer keeps no instance buffers, so scripts/test.sh runs this on the desktop renderer.


func _run() -> void:
	_far_plants_follow_the_pool()
	_kept_plants_bake_whole_as_plant_by_plant()
	finish()


func _far_plants_follow_the_pool() -> void:
	var flora := Flora.new(Terrain.new(), Ground.new())
	root.add_child(flora)
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	for pool: Flora.Pool in [flora.flowers, flora.ghost_flowers]:
		var far: MultiMeshInstance3D = pool.far_live
		check(far.layers == Quality.LADDER_LAYER, "the far representation leaves full-detail photos alone")
		check(far.multimesh.mesh.get_faces().size() == 3, "a far plant is one triangle")
		var p := pool.add(Transform3D(Basis.IDENTITY, Vector3(4, 0, 5)), Color.RED, Vector3(4, 0, 5))
		check(far.multimesh.visible_instance_count == 1, "painting shows a near and far instance together")
		_check_far_buffers(pool)
		p.set_shown(false)
		_check_far_buffers(pool)
		check(not p.shown(), "mowing addresses the same plant")
		p.set_shown(true)
		_check_far_buffers(pool)
		pool.keep()
		_check_far_buffers(pool)
		var cell: MultiMesh = pool._cell_of[0]
		check(pool.far.visible_instance_count == 1 and cell.instance_count == 1, "keeping retains the same far slot while baking its near cell")
		check(far.multimesh.instance_count == pool.capacity + pool.kept, "the far batch retains capacity for kept and painted slots")
		pool.add(FloraLayout.flower(Vector3(9, 0, 5), rng), Color.BLUE, Vector3(9, 0, 5))
		pool.repose(p, Transform3D(Basis.from_scale(Vector3.ONE * 1.2), p.foot()), Color.GREEN)
		_check_far_buffers(pool)
		pool.reset()
		_check_far_buffers(pool)
		check(far.multimesh.visible_instance_count == pool.kept, "reset leaves only the kept far plants")
	flora.queue_free()


func _check_far_buffers(pool: Flora.Pool) -> void:
	for i in pool.size():
		var source: MultiMesh = pool._cell_of[i] if i < pool.kept else pool._patch_of[i - pool.kept].mm
		var index: int = pool._index_in_cell[i] if i < pool.kept else pool._index_in_patch[i - pool.kept]
		check(source.buffer.slice(index * 20, (index + 1) * 20) == pool.far.buffer.slice(i * 20, (i + 1) * 20), "both representations contain identical transforms, colours and custom attributes")


## A wipe and its undo write the meadow's kept plants whole; what they write is what drawing each plant gives.
func _kept_plants_bake_whole_as_plant_by_plant() -> void:
	var flora := Flora.new(Terrain.new(), Ground.new())
	root.add_child(flora)
	var rng := RandomNumberGenerator.new()
	rng.seed = 17
	var pool := flora.flowers
	for k in 40:
		flora.add_flower(Vector3(rng.randf_range(-30, 30), 0, rng.randf_range(-30, 30)), rng)
	pool.keep()
	pool.ready_hidden()
	var buffers := func() -> Array: return pool._baked.keys().map(func(m: MultiMesh) -> PackedFloat32Array: return m.buffer)
	var shown: Array = buffers.call()
	for i in pool.kept:
		pool.plants[i].set_shown(false)
	var hidden: Array = buffers.call()
	check(hidden != shown, "hiding the kept plants one by one changes their buffers")
	for i in pool.kept:
		pool.plants[i].set_shown(true)
	check(buffers.call() == shown, "and showing them again restores them")
	pool.bake_kept(false)
	check(buffers.call() == hidden, "hiding them whole writes what hiding each does")
	check(range(pool.kept).all(func(i: int) -> bool: return not pool.plants[i].shown() and not pool.plants[i].drawn), "and leaves each hidden")
	pool.bake_kept(true)
	check(buffers.call() == shown, "showing them whole writes what showing each does")
	check(range(pool.kept).all(func(i: int) -> bool: return pool.plants[i].shown() and pool.plants[i].drawn), "and leaves each shown")
	pool.plants[3].set_shown(false)
	pool.plants[3].set_shown(true)
	check(buffers.call() == shown, "a plant hidden and shown after is drawn as it was kept")
	flora.queue_free()
