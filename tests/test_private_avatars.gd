extends "res://../tests/support/suite.gd"

## CAIRNFOLD_PRIVATE_AVATARS names a directory of model files kept out of this repository, each worn as "corpus N" in
## file order.

## Each frame the body steps sideways this far, for STEPS frames, then stands.
const STEP := 0.02
const STEPS := 20
const SWUNG := 0.005
## The 4 GB of data scripts/test.sh allows, less what the game holds before it reads a model.
const ROOM := 3500 << 20
## A Steam Frame's share for one player's textures, a budget scripts/read_peaks.py measures at: a desktop's holds the
## largest models' textures whole, past the cap.
const TEXTURES := 500 << 20


func _run() -> void:
	var dir := OS.get_environment("CAIRNFOLD_PRIVATE_AVATARS")
	var files := Array(DirAccess.get_files_at(dir) if dir != "" else PackedStringArray()).filter(func(f: String) -> bool: return f.get_extension() in Avatar.FILES)
	if files.is_empty():
		print("SKIPPED: CAIRNFOLD_PRIVATE_AVATARS names no directory of model files")
		finish()
		return
	files.sort()
	var exported := 0
	var worn := 0
	for n in files.size():
		var path := dir.path_join(files[n])
		if not FileAccess.file_exists(path):
			print("corpus %d: no exported model yet" % (n + 1))
			continue
		exported += 1
		worn += 1 if await _wears("corpus %d" % (n + 1), path) else 0
		# The game's frames free what a player took off; here nothing does, and a worn model holds up to 330 MB.
		Avatar.reap(true)
		AvatarModel.release_freed()
	print("worn: %d of %d exported" % [worn, exported])
	check(exported > 0, "the corpus holds an exported model")
	finish()


func _wears(label: String, path: String) -> bool:
	var bytes := FileAccess.get_file_as_bytes(path)
	var size := bytes.size() / 1048576.0
	var started := Time.get_ticks_msec()
	var worn := Avatar.read(bytes, ROOM, TEXTURES)
	bytes.clear()
	if worn == null:
		check(false, "%s: its %.0f MB model is read" % [label, size])
		return false
	var a := Avatar.open(worn, Color.WHITE, label)
	root.add_child(a)
	var eyes := Transform3D(Basis.IDENTITY, Vector3(0, a.eye_height, 0))
	a.pose(eyes, eyes * Avatar.AT_SIDES[0], eyes * Avatar.AT_SIDES[1])
	await frames(60)
	var count := a.physbone_count()
	var rest: Array[Vector3] = []
	for p in count:
		rest.append(a.to_local(a.tip(p)))
	var swing := PackedFloat32Array()
	swing.resize(count)
	for f in STEPS * 3:
		if f < STEPS:
			a.position.x += STEP
		await frames(1)
		for p in count:
			swing[p] = maxf(swing[p], a.to_local(a.tip(p)).distance_to(rest[p]))
	var swung := Array(swing).filter(func(d: float) -> bool: return d > SWUNG).size()
	print("%s: %.0f MB in %d ms, %d of %d PhysBones swing, the farthest %.3f m" % [label, size, Time.get_ticks_msec() - started, swung, count, Array(swing).max() if count else 0.0])
	check(count == 0 or swung > 0, "%s: a moving body swings %d of its %d PhysBones" % [label, swung, count])
	a.free()
	# A coroutine's locals outlive its return, until whoever awaited it next waits.
	worn = null
	return true
