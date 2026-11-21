extends SceneTree

## The game's run of a model under the evaluation core's reference script (avatar-core's `run` example writes
## `script.tsv`): the model read and opened as the game opens an avatar, each frame fed as the core's own run fed it,
## and its parameters, layer states and every node's local pose taken from the scene the core's output was applied to.
## Each frame goes through the avatar's own `run_frame`, the script's poses as their parts, as the core's run gave
## them, so the two runs get the same bits.
## godot4 --headless --path game --script ../scripts/avatar_run.gd -- CORE_RUN MODEL OUT
## OUT gets `params.tsv`, `states.tsv` and `locals.tsv` as change logs, `frame key value`, as the core's run writes them.

var _last := {}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	Budget.frame_deadline = false
	var args := OS.get_cmdline_user_args()
	if args.size() != 3:
		printerr("usage: avatar_run.gd -- CORE_RUN MODEL OUT")
		quit(2)
		return
	var worn := Avatar.read(FileAccess.get_file_as_bytes(args[1]))
	if worn == null:
		printerr("avatar_run: %s does not read" % args[1])
		quit(1)
		return
	var avatar := Avatar.open(worn, Color.WHITE)
	avatar.set_process(false)
	root.add_child(avatar)
	DirAccess.make_dir_recursive_absolute(args[2])
	var out := {}
	for name: String in ["params", "states", "locals"]:
		out[name] = FileAccess.open(args[2].path_join(name + ".tsv"), FileAccess.WRITE)
	var ev := avatar.evaluator
	var packed := worn.packed
	var model := avatar.get_child(0)
	var skeletons := {}
	var scene := {}
	for n in (packed.nodes as Array).size():
		if not (packed.skeletons[n] as NodePath).is_empty():
			var sk := model.get_node(packed.skeletons[n]) as Skeleton3D
			skeletons[n] = [sk, sk.find_bone(packed.bones[n])]
		else:
			scene[n] = model.get_node_or_null(packed.nodes[n])
	var script := FileAccess.open(args[0].path_join("script.tsv"), FileAccess.READ)
	if script == null:
		printerr("avatar_run: no script.tsv in %s" % args[0])
		quit(1)
		return
	var frames := 0
	var head := []
	var poses := []
	while not script.eof_reached():
		var f := script.get_line().split("\t")
		if f.size() < 3:
			continue
		if f[1] == "set" and f.size() < 5:
			printerr("avatar_run: a set line without its value and kind: %s" % "\t".join(f))
			quit(1)
			return
		match f[1]:
			"set":
				if f[4] == "1":
					ev.set_builtin(f[2], _bits(f[3])[0])
				else:
					ev.set_parameter(f[2], _bits(f[3])[0])
			"stand":
				ev.stand(int(f[2]))
			"head":
				var h := _bits(f[2])
				head = [Vector3(h[0], h[1], h[2]), Quaternion(h[3], h[4], h[5], h[6])]
			"pose":
				var p := _bits(f[3])
				poses.append([int(f[2]), Vector3(p[0], p[1], p[2]), Quaternion(p[3], p[4], p[5], p[6]), Vector3(p[7], p[8], p[9])])
			"frame":
				var r := _bits(f[4])
				avatar.run_frame(_bits(f[2])[0], _bits(f[3])[0], [Vector3(r[0], r[1], r[2]), Quaternion(r[3], r[4], r[5], r[6])], poses, head)
				poses = []
				_record(int(f[0]), ev, skeletons, scene, out)
				frames += 1
	for file: FileAccess in out.values():
		file.close()
	print("avatar_run: %d frames" % frames)
	quit(0)


## Each comma-separated hex f32 bit pattern as its float, exactly.
static func _bits(text: String) -> PackedFloat32Array:
	var b := PackedByteArray()
	for h in text.split(","):
		b.resize(b.size() + 4)
		b.encode_u32(b.size() - 4, h.hex_to_int())
	return b.to_float32_array()


## A node the scene has no Node3D for is the core's own output.
func _record(frame: int, ev: AvatarEvaluator, skeletons: Dictionary, scene: Dictionary, out: Dictionary) -> void:
	var params := ev.parameters()
	for name: String in params:
		_log(out.params, frame, name, String.num_scientific(float(params[name])))
	var states := ev.states()
	for name: String in states:
		_log(out.states, frame, name, states[name])
	for n in skeletons.size() + scene.size():
		var p: Vector3
		var q: Quaternion
		var s: Vector3
		if skeletons.has(n):
			var sk: Skeleton3D = skeletons[n][0]
			var b: int = skeletons[n][1]
			p = sk.get_bone_pose_position(b)
			q = sk.get_bone_pose_rotation(b)
			s = sk.get_bone_pose_scale(b)
		else:
			var t: Transform3D = scene[n].transform if scene[n] is Node3D else ev.local(n)
			p = t.origin
			q = t.basis.get_rotation_quaternion()
			s = t.basis.get_scale()
		_log(out.locals, frame, "local:%d" % n, ",".join([p.x, p.y, p.z, q.x, q.y, q.z, q.w, s.x, s.y, s.z].map(func(x: float) -> String: return String.num_scientific(x))))


func _log(file: FileAccess, frame: int, key: String, value: String) -> void:
	var k := file.get_path() + key
	if _last.get(k) != value:
		file.store_line("%d\t%s\t%s" % [frame, key, value])
		_last[k] = value
