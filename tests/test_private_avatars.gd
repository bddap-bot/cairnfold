extends "res://../tests/support/suite.gd"

## The avatar corpus never enters this repository. Its avatars.tsv lists each avatar by a key, and reference/<key>/
## holds the avatar.glb Avatar Workshop's Unity exporter wrote of it, the file a player wears.

## Each frame the body steps sideways this far, for STEPS frames, then stands.
const STEP := 0.02
const STEPS := 20
const SWUNG := 0.005
## scripts/test.sh caps a test's data at 4 GB: a read is admitted against that, as a headset admits one against its
## own memory.
const ROOM := 3 << 30


func _run() -> void:
	var dir := OS.get_environment("CAIRNFOLD_PRIVATE_AVATARS")
	if dir == "":
		dir = OS.get_environment("HOME").path_join(".local/share/vrchat-avatars")
	var keys := PackedStringArray()
	for line in FileAccess.get_file_as_string(dir.path_join("avatars.tsv")).split("\n", false):
		if not line.begins_with("#"):
			keys.append(line.get_slice("\t", 0))
	if keys.is_empty():
		print("SKIPPED: no private avatar corpus at %s" % dir)
		finish()
		return
	var worn := 0
	for n in keys.size():
		worn += 1 if await _wears("corpus %d" % (n + 1), dir.path_join("reference").path_join(keys[n]).path_join("avatar.glb")) else 0
	check(worn > 0, "the corpus's avatars within the limits wear: %d of %d" % [worn, keys.size()])
	finish()


## Whether it wore: a model past the read limits is refused, never worn in part.
func _wears(label: String, path: String) -> bool:
	var started := Time.get_ticks_msec()
	if not FileAccess.file_exists(path):
		print("%s: no exported model yet" % label)
		return false
	var bytes := FileAccess.get_file_as_bytes(path)
	var worn := Avatar.read(bytes, mini(Avatar.available_memory(), ROOM))
	var size := bytes.size() / 1048576.0
	bytes.clear()
	if worn == null:
		print("%s: its %.0f MB model is refused by the read limits" % [label, size])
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
	return true
