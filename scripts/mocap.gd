extends SceneTree

## Converts CMU recordings (LICENSE-CMU) and a MakeHuman pose (LICENSE-MakeHuman) into animations/wave.tres and
## animations/poses.json, inventing no pose; run as godot4 --headless --path game --script ../scripts/mocap.gd

const SOURCE := "res://../third_party/"
## [name, CMU trial or BVH file, frame number, mirrored left for right, sits on a support with the feet on lower ground,
## hands under the chin].
const POSES := [
	["back", "140_08", 1, false, false, false],
	["side", "140_03", 1, false, false, false],
	["side, mirrored", "140_03", 1, true, false, false],
	["front", "140_01", 1, false, false, false],
	["sitting, hands forward", "82_05", 1, false, false, false],
	["sitting, leaning back", "82_05", 2197, false, false, false],
	["sitting on a ledge", "14_31", 721, false, true, false],
	["front, on the elbows", "makehuman/sohh_lying.bvh", 1, false, false, true],
]
## The head and hands follow tracking instead; the upper arm stays to say which way the elbow points.
const BONES := {
	"hips": "root", "spine": "lowerback", "chest": "upperback", "upperChest": "thorax", "neck": "lowerneck",
	"leftShoulder": "lclavicle", "leftUpperArm": "lhumerus", "leftUpperLeg": "lfemur", "leftLowerLeg": "ltibia",
	"leftFoot": "lfoot", "leftToes": "ltoes",
	"rightShoulder": "rclavicle", "rightUpperArm": "rhumerus", "rightUpperLeg": "rfemur", "rightLowerLeg": "rtibia",
	"rightFoot": "rfoot", "rightToes": "rtoes",
}
## The recordings face +Z; a Godot camera, and so a standing player, looks down -Z.
const TURN := Basis(Vector3.UP, PI)


func rotation(degrees: Array) -> Basis:
	return Basis(Vector3.BACK, deg_to_rad(degrees[2])) * Basis(Vector3.UP, deg_to_rad(degrees[1])) * Basis(Vector3.RIGHT, deg_to_rad(degrees[0]))


func skeleton(file: String) -> Dictionary:
	var bones := {}
	var parents := {}
	var section := ""
	var bone := {}
	for line in FileAccess.open(SOURCE + "cmu/" + file, FileAccess.READ).get_as_text().split("\n"):
		var words := line.strip_edges().split(" ", false)
		if words.is_empty():
			continue
		if words[0].begins_with(":"):
			section = words[0]
		if section == ":bonedata":
			match words[0]:
				"begin": bone = {"dof": []}
				"name": bone.name = words[1]
				"direction": bone.direction = Vector3(float(words[1]), float(words[2]), float(words[3]))
				"length": bone.length = float(words[1])
				"axis": bone.axis = rotation([float(words[1]), float(words[2]), float(words[3])])
				"dof": bone.dof = Array(words.slice(1))
				"end": bones[bone.name] = bone
		elif section == ":hierarchy" and words.size() > 1:
			for child in words.slice(1):
				parents[child] = words[0]
	return {"bones": bones, "parents": parents}


func frames(file: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for line in FileAccess.open(SOURCE + "cmu/" + file, FileAccess.READ).get_as_text().split("\n"):
		var words := line.strip_edges().split(" ", false)
		if words.is_empty() or words[0].begins_with("#") or words[0].begins_with(":"):
			continue
		if words.size() == 1:
			out.append({})
		else:
			out[-1][words[0]] = Array(words.slice(1)).map(func(v: String) -> float: return float(v))
	return out


func posed(skel: Dictionary, f: Dictionary) -> Dictionary:
	var r: Array = f.get("root", [0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	var poses := {"root": Transform3D(rotation(r.slice(3)), Vector3(r[0], r[1], r[2]))}
	for name: String in skel.parents:
		var b: Dictionary = skel.bones[name]
		var angles := [0.0, 0.0, 0.0]
		for j in b.dof.size() if f.has(name) else 0:
			angles[["rx", "ry", "rz"].find(b.dof[j])] = f[name][j]
		var basis: Basis = poses[skel.parents[name]].basis * b.axis * rotation(angles) * b.axis.inverse()
		poses[name] = Transform3D(basis, poses[skel.parents[name]].origin + basis * b.direction * b.length)
	return poses


func eyes(skel: Dictionary, poses: Dictionary) -> Transform3D:
	var head: Transform3D = poses.head
	return Transform3D(head.basis * TURN, (poses[skel.parents.head].origin + head.origin) * 0.5)


func _initialize() -> void:
	var folder: String = (Array(OS.get_cmdline_user_args()) + ["res://animations"])[0]
	var error := _wave(folder)
	if error == OK:
		error = _poses(folder)
	quit(error)


func _wave(folder: String) -> Error:
	var skel := skeleton("141.asf")
	var recorded := frames("141_16.amc")
	var animation := Animation.new()
	animation.length = (recorded.size() - 1) / 120.0
	for side in ["left", "right"]:
		for type in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D]:
			var track := animation.add_track(type)
			animation.track_set_path(track, NodePath(side))
	var scale := 0.0
	for i in recorded.size():
		var poses := posed(skel, recorded[i])
		var head: Vector3 = poses.head.origin
		if i == 0:
			var floor_y := minf(poses.ltoes.origin.y, poses.rtoes.origin.y)
			scale = Rig.EYE / (head.y - floor_y)
		# Remove the actor's heading; the player's yaw supplies it in game.
		var forward: Vector3 = poses.root.basis * Vector3.BACK
		var level := Basis(Vector3.UP, atan2(forward.x, forward.z))
		var facing := TURN * level.inverse()
		for s in 2:
			var name: String = ["lhand", "rhand"][s]
			var hand: Transform3D = poses[name]
			# T-pose hands point outward, palms down: this reframes them to a controller's -Z aim, palm inward.
			var aim := hand.basis * Basis.looking_at(skel.bones[name].direction, Vector3.BACK)
			animation.position_track_insert_key(s * 2, i / 120.0, facing * (hand.origin - head) * scale)
			animation.rotation_track_insert_key(s * 2 + 1, i / 120.0, (facing * aim).get_rotation_quaternion())
	var error := ResourceSaver.save(animation, folder.path_join("wave.tres"))
	print("wave: %d captured frames at 120 Hz, %.3f seconds; save %d" % [recorded.size(), animation.length, error])
	return error


## In metres on a floor at y = 0, heading removed, facing -Z: `bones` quaternions [x, y, z, w] from the T-pose; `eyes`
## basis columns then origin; `hands` left and right; `seat` the hips' height on a support, else 0.
func _poses(folder: String) -> Error:
	var out := []
	var cmu := {}
	for p: Array in POSES:
		var r: Dictionary = _bvh(p[1], p[2], p[3]) if p[1].ends_with(".bvh") else _cmu(p[1], p[2], p[3], cmu)
		var poses: Dictionary = r.poses
		var floor_y: float = r.floor
		var scale: float = r.scale
		var at: Transform3D = poses.eyes
		var forward := at.basis * Vector3.FORWARD
		# Looking up or down, the hips-to-head line stands in for the heading.
		var flat: Vector3 = Vector3(forward.x, 0, forward.z) if Vector2(forward.x, forward.z).length() > 0.3 else (poses.head.origin - poses.root.origin) * Vector3(1, 0, 1)
		var hands: Array = [poses.lhand.origin, poses.rhand.origin]
		if p[5]:
			# The recorded head looks aside; the player propped on the elbows looks where the body faces, at its pitch, so
			# the neck keeps its bend but not its twist.
			var ahead: Vector3 = ((poses.head.origin - poses.root.origin) * Vector3(1, 0, 1)).normalized()
			var chin: Vector3 = at.affine_inverse() * poses.chin.origin
			at = Transform3D(Basis.looking_at(ahead * Vector2(forward.x, forward.z).length() + Vector3.UP * forward.y), at.origin)
			flat = ahead
			hands = [at * chin, at * chin]
			var neck: Transform3D = poses.lowerneck
			var on := (poses.thorax as Transform3D).basis.get_rotation_quaternion()
			var turn := on.inverse() * neck.basis.get_rotation_quaternion()
			var twist := Quaternion(0, turn.y, 0, turn.w).normalized()
			poses.lowerneck = Transform3D(Basis(on * turn * twist.inverse()), neck.origin)
		var level := Basis(Vector3.UP, atan2(-flat.x, -flat.z)).inverse()
		var place := func(v: Vector3) -> Vector3: return level * Vector3(v.x - at.origin.x, (v.y - floor_y), v.z - at.origin.z) * scale
		var bones := {}
		for b: String in BONES:
			var q := (level * (poses[BONES[b]] as Transform3D).basis * TURN).get_rotation_quaternion()
			bones[b] = [q.x, q.y, q.z, q.w]
		var e := Transform3D(level * at.basis, place.call(at.origin))
		hands = hands.map(place)
		out.append({
			"name": p[0], "trial": p[1], "frame": p[2], "mirrored": p[3], "bones": bones,
			"eyes": [e.basis.x.x, e.basis.x.y, e.basis.x.z, e.basis.y.x, e.basis.y.y, e.basis.y.z, e.basis.z.x, e.basis.z.y, e.basis.z.z, e.origin.x, e.origin.y, e.origin.z],
			"hands": hands.map(func(v: Vector3) -> Array: return [v.x, v.y, v.z]),
			"seat": (poses.root.origin.y - floor_y) * scale if p[4] else 0.0,
		})
		print("poses: %s from %s frame %d%s: eyes %.2f m up" % [p[0], p[1], p[2], ", mirrored" if p[3] else "", e.origin.y])
	var f := FileAccess.open(folder.path_join("poses.json"), FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(out, "\t") + "\n")
	return OK


## {poses: CMU bone -> its turn from the T-pose at its far end, plus `eyes`; floor: lowest height; scale: to metres}.
func _cmu(trial: String, frame: int, mirrored: bool, cache: Dictionary) -> Dictionary:
	var subject := trial.get_slice("_", 0)
	if not cache.has(subject):
		cache[subject] = skeleton(subject + ".asf")
	if not cache.has(trial):
		cache[trial] = frames(trial + ".amc")
	var skel: Dictionary = cache[subject]
	var rest := posed(skel, {})
	var poses := posed(skel, cache[trial][frame - 1])
	if mirrored:
		poses = _mirrored(poses)
	poses.eyes = eyes(skel, poses)
	return {
		"poses": poses,
		"floor": poses.values().reduce(func(m: float, t: Transform3D) -> float: return minf(m, t.origin.y), INF),
		"scale": Rig.EYE / (eyes(skel, rest).origin.y - minf(rest.ltoes.origin.y, rest.rtoes.origin.y)),
	}


## MakeHuman's default skeleton, as `_cmu` names its bones: [joint whose turn it takes, the joint at its far end].
const MAKEHUMAN := {
	"root": ["root", "root"], "lowerback": ["spine04", "spine03"], "upperback": ["spine03", "spine02"],
	"thorax": ["spine02", "neck01"], "lowerneck": ["neck01", "head"], "head": ["head", "head"],
	"lclavicle": ["shoulder01.L", "upperarm01.L"], "lhumerus": ["upperarm01.L", "lowerarm01.L"], "lhand": ["wrist.L", "wrist.L"],
	"lfemur": ["upperleg02.L", "lowerleg01.L"], "ltibia": ["lowerleg01.L", "foot.L"], "lfoot": ["foot.L", "toe3-1.L"],
	"ltoes": ["toe3-1.L", "toe3-2.L"],
	"rclavicle": ["shoulder01.R", "upperarm01.R"], "rhumerus": ["upperarm01.R", "lowerarm01.R"], "rhand": ["wrist.R", "wrist.R"],
	"rfemur": ["upperleg02.R", "lowerleg01.R"], "rtibia": ["lowerleg01.R", "foot.R"], "rfoot": ["foot.R", "toe3-1.R"],
	"rtoes": ["toe3-1.R", "toe3-2.R"],
	"chin": ["special04", "special04"],
}
## MakeHuman's BVH stands Z up facing -Y; `_cmu`'s recordings stand Y up facing +Z.
const UPRIGHT := Basis(Vector3.RIGHT, -PI / 2)


## As `_cmu`, from a BVH file's frame.
func _bvh(file: String, frame: int, mirrored: bool) -> Dictionary:
	var text := FileAccess.open(SOURCE + file, FileAccess.READ).get_as_text().replace("\t", " ").replace("\n", " ").replace("\r", " ").split(" ", false)
	var joints: Array[Dictionary] = []
	var stack: Array[int] = []
	var i := 0
	while text[i] != "MOTION":
		match text[i]:
			"ROOT", "JOINT":
				joints.append({"name": text[i + 1], "parent": -1 if stack.is_empty() else stack[-1], "offset": Vector3.ZERO, "channels": []})
				i += 1
			"End":
				joints.append({"name": "", "parent": stack[-1], "offset": Vector3.ZERO, "channels": []})
			"{":
				stack.append(joints.size() - 1)
			"}":
				stack.pop_back()
			"OFFSET":
				joints[stack[-1]].offset = Vector3(float(text[i + 1]), float(text[i + 2]), float(text[i + 3]))
				i += 3
			"CHANNELS":
				joints[stack[-1]].channels = Array(text.slice(i + 2, i + 2 + int(text[i + 1])))
				i += 1 + int(text[i + 1])
		i += 1
	i += 6
	var channels := 0
	for j in joints:
		channels += j.channels.size()
	i += (frame - 1) * channels
	var at := {}
	var rest := {}
	var floor_y := INF
	var rest_floor := INF
	for k in joints.size():
		var j := joints[k]
		var local := Transform3D(Basis.IDENTITY, j.offset)
		for c: String in j.channels:
			var v := float(text[i])
			i += 1
			match c:
				"Xposition": local.origin.x = v
				"Yposition": local.origin.y = v
				"Zposition": local.origin.z = v
				"Xrotation": local.basis *= Basis(Vector3.RIGHT, deg_to_rad(v))
				"Yrotation": local.basis *= Basis(Vector3.UP, deg_to_rad(v))
				"Zrotation": local.basis *= Basis(Vector3.BACK, deg_to_rad(v))
		var parent: int = j.parent
		var world: Transform3D = local if parent < 0 else at[parent] * local
		var standing: Vector3 = j.offset if parent < 0 else rest[parent] + j.offset
		at[k] = world
		rest[k] = standing
		floor_y = minf(floor_y, (UPRIGHT * world.origin).y)
		rest_floor = minf(rest_floor, (UPRIGHT * standing).y)
	var named := {}
	for k in joints.size():
		named[joints[k].name] = k
	var poses := {}
	for b: String in MAKEHUMAN:
		var turn: Basis = at[named[MAKEHUMAN[b][0]]].basis
		var basis := UPRIGHT * turn * UPRIGHT.inverse()
		if b.ends_with("clavicle") or b.ends_with("humerus"):
			# MakeHuman's rest hangs the arms down; the T-pose holds them level.
			var down: Vector3 = (UPRIGHT * (rest[named[MAKEHUMAN[b][1]]] - rest[named[MAKEHUMAN[b][0]]])).normalized()
			basis *= Basis(Quaternion(Vector3.RIGHT if b.begins_with("l") else Vector3.LEFT, down))
		poses[b] = Transform3D(basis, UPRIGHT * at[named[MAKEHUMAN[b][1]]].origin)
	var eye_at: Vector3 = UPRIGHT * (at[named["eye.L"]].origin + at[named["eye.R"]].origin) * 0.5
	poses.eyes = Transform3D(poses.head.basis * TURN, eye_at)
	if mirrored:
		poses = _mirrored(poses)
	var standing_eyes: float = (UPRIGHT * (rest[named["eye.L"]] + rest[named["eye.R"]]) * 0.5).y
	return {"poses": poses, "floor": floor_y, "scale": Rig.EYE / (standing_eyes - rest_floor)}


func _mirrored(poses: Dictionary) -> Dictionary:
	var m := Basis(Vector3(-1, 0, 0), Vector3.UP, Vector3.BACK)
	var out := {}
	for name: String in poses:
		var other := name
		if name.begins_with("l") and poses.has("r" + name.substr(1)) and name != "lowerback" and name != "lowerneck":
			other = "r" + name.substr(1)
		elif name.begins_with("r") and poses.has("l" + name.substr(1)) and name != "root":
			other = "l" + name.substr(1)
		var t: Transform3D = poses[name]
		out[other] = Transform3D(m * t.basis * m, m * t.origin)
	return out
