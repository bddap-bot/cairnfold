class_name Avatar
extends Node3D

## A creator's avatar as its model holds it, run by the Avatar Workshop evaluation core: the game places the bones it
## tracks or solves, and the core animates the rest, its PhysBones, constraints and contacts. A file past the limits
## below is refused, never decimated: its meshes keep every triangle their author made.

const AvatarScene = preload("res://addons/avatar_workshop/avatar_scene.gd")
const BUILT_IN: Array[String] = ["res://avatars/pebble.vrm", "res://avatars/acorn.vrm", "res://avatars/hood.vrm"]
## A model file (Avatar Workshop's Unity exporter writes one) or a VRM 1.0 or 0.x.
const FILES: Array[String] = ["glb", "vrm"]
## Avatar Workshop's fixture: every PhysBone, constraint, contact and menu control kind.
const FIXTURE := "res://addons/avatar_workshop/unity-synthetic.glb"
## The quality key of `bespoke()`, apart from the fixture's own.
const BESPOKE := FIXTURE + "#bespoke"
## Two Quest 2 reads of a 94 MiB file ran with the low-memory killer taking background apps but never the game.
## The pixels decoded in all cost time, not memory, so they set no floor (docs/multiplayer.md, "Limits").
const FLOOR_BYTES := 100 << 20
## Past the core's catch-up limit, a quarter second, so its PhysBones start afresh where the body stands.
const RESTART_S := 1.0
## What a read holds at its peak for each byte or count its header gives (`needs`), fitted over the reference corpus as
## scripts/read_peaks.py measures it (docs/multiplayer.md, "Limits").
const READ_BASE := 170 << 20
const READ_PER_BYTE := 2.0
const READ_PER_JSON_BYTE := 42.0
const READ_PER_TEXTURE_BYTE := 1.5
const READ_PER_WIDEST_PIXEL := 16.0
const READ_PER_VERTEX := 150.0
const READ_PER_BLENDED_VERTEX := 40.0
## What a read leaves available.
const READ_LOW := 512 << 20
## What a Quest 2's game and seven heavy avatars need besides textures: it leaves each the 8.4 million texels seven ran
## at, not the twice that which ran out of memory (docs/multiplayer.md, "Limits").
const MEMORY_FLOOR := 1700 << 20
## The most a wheel figure's textures hold, mipmaps included: the dial draws it a few centimetres tall, and every file
## in the folder holds one.
const FIGURE_TEXTURE_BYTES := 4 << 20
## The floors beside FLOOR_BYTES (`within_floors`): the widest image a Quest 2 decoded behind MEMORY_FLOOR, and no fewer
## JSON bytes and vertices than any corpus avatar of FLOOR_BYTES holds.
const FLOOR_JSON_BYTES := 16 << 20
const FLOOR_IMAGES := 256
const FLOOR_IMAGE_PIXELS := 4096 * 4096
const FLOOR_VERTICES := 1000000
const FLOOR_BLENDED_VERTICES := 12000000
## A GPU allocation, however small the image.
const IMAGE_BYTES := 64 << 10
## The pixels a file may have decoded in all, on any device: a blank 4096 px square is 16 KB of file and a seventh of a
## second of a worker's time, so without it a small file of them holds the reader for hours.
const MAX_DECODE_PIXELS := 256 * 4096 * 4096
## WebP's widest, within a GPU texture's 16384 px; the memory budget, not this, sets the side each is held at.
const MAX_IMAGE_SIDE := 16383
## A creator's fallback for `name.glb` or `name.vrm` is `name.fallback.glb` or `name.fallback.vrm` beside it.
const FALLBACK := ".fallback"
## Every figure standing for someone but the wearer.
const DRAWN := &"drawn_avatars"
## A model faces +Z.
const FACING := Basis(Vector3.UP, PI)
## Without a descriptor's view position, the eyes sit this far above the head bone.
const EYES_OVER_HEAD := Vector3(0, 0.06, 0)
const NEEDS: Array[String] = ["hips", "head", "leftHand", "rightHand"]
## Body frame, forward -Z: down, out to the side, a little back.
const ELBOW := Vector3(0.5, -1.0, 0.4)
const BEND := 0.4
const LOOK := deg_to_rad(20.0)
const CROUCH_BEND := 1.2
const MAX_BEND := 1.2
## In leg lengths: a leg straight at rest has no slack, so the shin's skin stretches to keep a foot down before it lifts.
const STRETCH := 0.06
## How far a planted foot turns from its rest to keep its toes on the ground: down to stand on them where the leg falls
## short, up where the ground under them rises.
const TOES_DOWN := deg_to_rad(60.0)
const TOES_UP := deg_to_rad(30.0)
## Over eye height: a person's eyes stand this far ahead of their shoulders. An avatar whose eyes stand farther ahead
## carries its body forward under the wearer's eyes until its shoulders are where the wearer's are, or arms reaching out
## from shoulders set back would fall short of the wearer's hands.
const SHOULDERS_BEHIND := 0.055
const CENTER := 0.3
## So an arm a recording held straight still bends one way.
const ELBOW_HINT := 0.3
## Parents first, as _blend reads them.
const BODY: Array[String] = ["hips", "spine", "chest", "upperChest", "neck", "leftShoulder", "rightShoulder", "leftUpperLeg", "leftLowerLeg", "leftFoot", "leftToes", "rightUpperLeg", "rightLowerLeg", "rightFoot", "rightToes"]
const PARENT := {
	"spine": "hips", "chest": "spine", "upperChest": "chest", "neck": "upperChest", "head": "neck",
	"leftShoulder": "upperChest", "rightShoulder": "upperChest", "leftUpperLeg": "hips", "rightUpperLeg": "hips",
	"leftLowerLeg": "leftUpperLeg", "rightLowerLeg": "rightUpperLeg", "leftFoot": "leftLowerLeg", "rightFoot": "rightLowerLeg",
	"leftToes": "leftFoot", "rightToes": "rightFoot",
}
## Not zero, so normals keep their directions.
const GONE := Basis(Vector3(1e-6, 0, 0), Vector3(0, 1e-6, 0), Vector3(0, 0, 1e-6))
const AT_SIDES: Array[Transform3D] = [Transform3D(Basis(Vector3.RIGHT, -1.2), Vector3(-0.3, -0.65, 0.05)), Transform3D(Basis(Vector3.RIGHT, -1.2), Vector3(0.3, -0.65, 0.05))]

## Thumb to little, palm outward; BENDS, the radians each bone turns as its finger closes.
const FINGERS := [["ThumbProximal", "ThumbIntermediate", "ThumbDistal"], ["IndexProximal", "IndexIntermediate", "IndexDistal"], ["MiddleProximal", "MiddleIntermediate", "MiddleDistal"], ["RingProximal", "RingIntermediate", "RingDistal"], ["LittleProximal", "LittleIntermediate", "LittleDistal"]]
const BENDS := [[0.3, 0.5, 0.8], [1.3, 1.6, 1.1], [1.4, 1.6, 1.1], [1.4, 1.6, 1.1], [1.4, 1.5, 1.0]]

class Joint:
	var bone: int
	## The model node the evaluation core poses it as.
	var node: int
	## Model space, as `at` is.
	var rest: Transform3D
	var at: Transform3D
	## The nearest placed bone above; nothing between them moves, so a pose finds the frame without walking the skeleton.
	var base: Joint
	var offset: Transform3D

## upper and lower are null on a limb without them.
class Limb:
	var upper: Joint
	var lower: Joint
	var end: Joint
	var upper_length: float
	var lower_length: float
	## Body frame.
	var bend: Vector3
	var upper_bind: Basis
	var lower_bind: Basis

	func _init(up: Joint, low: Joint, to: Joint, facing: Basis, bend_at_rest: Vector3) -> void:
		bend = bend_at_rest
		upper = up
		lower = low
		end = to
		if not upper:
			return
		var u := upper.rest.origin
		var l := lower.rest.origin
		var e := end.rest.origin
		upper_length = l.distance_to(u)
		lower_length = e.distance_to(l)
		upper_bind = Avatar._frame(facing * (l - u), bend_at_rest).transposed() * facing * upper.rest.basis
		lower_bind = Avatar._frame(facing * (e - l), bend_at_rest).transposed() * facing * lower.rest.basis

class Arm extends Limb:
	## From Hand.palm's frame.
	var grip: Basis
	## Hand-bone space: halfway along the middle metacarpal, where a hand closes round a controller's grip.
	var palm := Vector3.ZERO

	func wrist(at: Transform3D) -> Transform3D:
		var b := at.basis * grip
		return Transform3D(b, at.origin - b * palm)

class Leg extends Limb:
	## Body frame, under the standing centre of mass; `ankle` is its height over the floor.
	var place: Vector3
	var ankle: float
	## Body frame, from the ankle to the toes, or to the sole's front where the file has no toes.
	var toe: Vector3

## One read of a file, shared by every avatar wearing it.
class Worn:
	## AvatarScene.pack's.
	var packed: Dictionary
	## The lighter avatar its creator made for a headset that cannot draw this one, read with it (`split`); null for none.
	var fallback: Worn
	## Appended to the file's key to name this read's ways (`ways`): "" for the file, `FALLBACK` for its fallback.
	var part := ""
	## Its images' bytes as held, mipmaps included, which a fallback takes from the file's share of texture memory.
	var texture_bytes := 0
	## A stand-in body's (AvatarImport.colour).
	var colour := Color.WHITE
	## Each humanoid part the body moves (lowerCamel of Unity's HumanBodyBones) to its model node, all on one skeleton.
	var humanoid := {}
	## Where its eyes are at rest, in the scene as its glTF places the avatar.
	var eye: Vector3
	## Whether a material reads AudioLink (AvatarModel.audio_link); an avatar wearing it joins AudioLink.READERS.
	var reads_audio_link := false
	## Figures built off the main thread, detached until `open` takes them, each for the `Kind` it was built as: the player and
	## teleport preview take one each. A superseded read may use neither.
	var prepared: Array[Avatar] = []
	var _building := -1
	var _built: Array[Avatar] = []

	func prepare_player() -> void:
		BaseMaterial3D.hold_changes()
		for i in 2:
			Avatar.trace_import("instance")
			prepared.append(Avatar._figure(packed, humanoid, eye, Kind.OWN))
		BaseMaterial3D.make_held_changes()

	## Whether `count` figures of it are prepared to be drawn `way`. Building one takes up to seconds, so what is missing is
	## started on a worker.
	func ready(way: Way = null, count := 1) -> bool:
		if _building >= 0 and WorkerThreadPool.is_task_completed(_building):
			WorkerThreadPool.wait_for_task_completion(_building)
			_building = -1
			prepared.append_array(_built)
			_built.clear()
		var kind := Avatar.kind_of(way)
		var missing := 0 if packed.is_empty() else count - prepared.filter(func(a: Avatar) -> bool: return a._kind == kind).size()
		if missing > 0 and _building < 0:
			# Named here, since a task holding this object would keep it from ever being let go.
			var of := [packed, humanoid, eye, kind]
			var into := _built
			_building = WorkerThreadPool.add_task(func() -> void:
				BaseMaterial3D.hold_changes()
				for i in missing:
					into.append(Avatar._figure.callv(of))
				BaseMaterial3D.make_held_changes())
		return missing <= 0

	func take(kind: Kind) -> Avatar:
		for i in range(prepared.size() - 1, -1, -1):
			if prepared[i]._kind == kind:
				return prepared.pop_at(i)
		return Avatar._figure(packed, humanoid, eye, kind)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE:
			var held: Array = [packed] + prepared if not packed.is_empty() else []
			packed = {}
			prepared = []
			Avatar._let_go(held, _building, _built)


## What a figure is built to be drawn as: a body no way names, another player's file whole or plain, or its wearer's own.
enum Kind { BODY, WHOLE, PLAIN, OWN, OWN_PLAIN }

## One way of drawing a player's file, People pricing each by its key (`ways`).
class Way:
	var key: String
	var worn: Worn
	## Lit once a vertex, without normal maps or emission (AvatarImport.plain), and casting no shadow.
	var plain: bool
	## Drawn for its wearer, who sees it from its own eyes.
	var own: bool

	func _init(named: String, read: Worn, cheap: bool, mine := false) -> void:
		key = named
		worn = read
		plain = cheap
		own = mine


## A built-in's path, or the hash of a player's own file.
var source := ""
var worn: Worn
## The read's: a prepared figure holds no `Worn`, which holds it.
var _packed: Dictionary
var _kind: Kind
## How a player's file is drawn; null for a built-in or a built-in standing in.
var way: Way
var tint: Color
var eye_height := 0.0
var eyes := Transform3D.IDENTITY
var hands: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
var curls := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
## Per hand: [bone, rest rotation, curl axis in bone space, closed angle, finger, node].
var _fingers: Array = [[], []]
## The finger and eye bones the game turns, each [model node, local pose], set again before every frame: the skeleton
## holds the core's last output, and its rounding compounds when read back.
var _turned := {}
var palms: Array[Transform3D] = [Transform3D.IDENTITY, Transform3D.IDENTITY]
var look := Vector3.FORWARD
var torso := NAN
var gait: Gait
var ground := Callable()
var posture := Posture.new()
## Drawn in place of the file its player wears: a built-in, or its creator's fallback. Its PhysBones are not the file's, by
## whose numbers players grab them.
var stand_in := false
## Set at a cut, and on a figure built away from its place: its next frame restarts its PhysBones, which would otherwise
## swing from where it was.
var restart := false
var evaluator: AvatarEvaluator
var menu: AvatarMenu
## The host's name for this avatar's player, naming its hands to the avatars around it.
var player := 0
## The other avatars' AvatarHands, for the next frame.
var others: Array = []
var capsules: Array[PackedVector4Array] = [PackedVector4Array(), PackedVector4Array()]
## Per held PhysBone, [peer, side, model node] and for tracked hands the capsule start index and fraction along it.
var holders := {}
## Repeat pose requests until the next grip so a dropped release packet cannot lose one.
var pose_requests := PackedInt32Array()
## The PhysBones the core holds, each to the holder it was grabbed for.
var _gripped := {}
var _model: Node3D
## Its meshes as its wearer's eyes see them, each by the mesh it stands beside, detached until `layer_for_wearer` puts them there.
var _headless := {}
var _swaying: Array[MeshInstance3D] = []
var _skeleton: Skeleton3D
var _joints := {}
var _facing := FACING
var _eye_to_head: Transform3D
## Model space: where a person's neck would turn the head, which the standing body hangs from, so a head looked down
## or up moves its eyes and leaves the body where it stood.
var _neck: Vector3
## Model space: between the shoulders, where a bending body turns, so the shoulders stay where they stood upright and
## the arms reach as far bent as upright; the neck turns to meet the head.
var _bend_at: Vector3
var _hips: Joint
var _tops: Array[Joint] = []
var _head: Joint
var _arms: Array[Arm] = []
var _legs: Array[Leg] = []
## _body_parent: nearest humanoid parent's index in _body, -1 for the hips; _turns: per Posture.poses, per joint.
var _body: Array[Joint] = []
var _body_parent := PackedInt32Array()
var _head_parent := 0
var _turns: Array[Array] = []
## Null standing.
var _upper_turns: Array[Array] = []
var _alone: Array[Array] = []
## -2 standing, rests restored; otherwise the pose last shown alone, -1 none.
var _settled := -1
var _unposed := 0.0
## Left then right, with each one's rotations looking straight, left, right, up and down.
var _eyes: Array = []
var _gaze := Vector2.ZERO
var _blink_time := 0.0
var _tracked_hands := 0
## The joints the last `pose` placed, as a set.
var _placed := {}
## The skeleton's frame in the model's, and where the core's root sits in it (AvatarEvaluator.space): the model's
## top node above the hips, which the core holds at the root, fixed or, a bone the game places, where it places it.
var _skeleton_frame: Transform3D
var _root_frame: Transform3D
var _root_joint: Joint
var _restyler: AvatarScene.Restyler
var _evaluated := false
## Whether its core has run a frame, so has PhysBones to restart.
var _begun := false
var _processed := -1
## The main thread's time in its last frame's evaluation.
var core_ms := 0.0
## Held: a mesh frees its own materials before its render instance, whose teardown then reads them.
var _tints: Array[StandardMaterial3D] = []


## Optional observer for load tests. Called on the thread doing the work.
static var on_import: Callable
## Read before the garden and avatars load: later, the game's own memory counts twice against MEMORY_FLOOR.
static var launch_memory := available_memory()
## Since the metrics last took them.
static var core_us := 0
## A worker may let go of a read too, hence the lock.
static var _going: Array[Going] = []
static var _going_lock := Mutex.new()
static var _built_in := {}
static var _reading := 0
static var _reading_lock := Mutex.new()


static func built_in(i: int) -> Worn:
	var path := BUILT_IN[posmod(i, BUILT_IN.size())]
	if not _built_in.has(path):
		_built_in[path] = read(FileAccess.get_file_as_bytes(path))
	return _built_in[path]


static func trace_import(operation: String) -> void:
	if on_import.is_valid():
		on_import.call(operation)


## The file at `path` with its creator's fallback beside it appended (`split`), as it travels: both or neither, so the
## pair has one key.
static func file_bytes(path: String, available := available_memory()) -> PackedByteArray:
	trace_import("read")
	var files := [FileAccess.open(path, FileAccess.READ)]
	var back := fallback_of(path)
	if back != "":
		files.append(FileAccess.open(back, FileAccess.READ))
	var length := 0
	for f: FileAccess in files:
		length += f.get_length() if f != null else 0
	var why := ""
	for f: FileAccess in files:
		why = unread(f, length, available) if why == "" else why
	var bytes := PackedByteArray()
	for f: FileAccess in files:
		if why == "":
			bytes.append_array(f.get_buffer(f.get_length()))
	if why == "" and bytes.size() != length:
		why = "it gave %d of its %d bytes" % [bytes.size(), length]
	if why != "":
		print("avatar: unread: %s: %s" % [path, why])
		return PackedByteArray()
	return bytes


static func fallback_of(path: String) -> String:
	for extension in FILES:
		var back := path.get_basename() + FALLBACK + "." + extension
		if FileAccess.file_exists(back):
			return back
	return ""


static func is_fallback(file: String) -> bool:
	return file.get_basename().ends_with(FALLBACK)


static func unread(f: FileAccess, length: int, available: int) -> String:
	if f == null:
		return "it did not open: %s" % error_string(FileAccess.get_open_error())
	if length == 0:
		return "it is empty"
	if length > max_bytes(available - _reading):
		return "%.1f MB is past the %.1f MB the memory reads" % [length / 1048576.0, max_bytes(available - _reading) / 1048576.0]
	return ""


## The longest file any header lets this device read.
static func max_bytes(available := available_memory()) -> int:
	return maxi(FLOOR_BYTES, int((available - READ_LOW - READ_BASE) / READ_PER_BYTE))


## What reading a file within `budget` bytes of textures holds at its peak.
static func needs(header: AvatarImport.Header, budget: int) -> int:
	var widest := 0
	for size in header.images:
		widest = maxi(widest, size.x * size.y)
	var textures := whole_textures(header.images)
	textures /= shrink_for(textures, budget) ** 2
	var sum := READ_BASE + READ_PER_BYTE * header.file_bytes + READ_PER_JSON_BYTE * header.json_bytes
	sum += READ_PER_TEXTURE_BYTE * (textures + IMAGE_BYTES * header.images.size()) + READ_PER_WIDEST_PIXEL * widest
	sum += READ_PER_VERTEX * header.vertices + READ_PER_BLENDED_VERTEX * header.blended_vertices
	return int(minf(sum, 1 << 60))


static func whole_textures(images: Array[Vector2i]) -> int:
	return AvatarImport.pixels(images) * 4 * 4 / 3


## Every device reads a file within these, whatever memory it reports: a Quest 2 reports too little for files it reads.
## `together`: the file's bytes and those of the fallback read beside it.
static func within_floors(header: AvatarImport.Header, together: int) -> bool:
	return maxi(together, header.file_bytes) <= FLOOR_BYTES and header.json_bytes <= FLOOR_JSON_BYTES and header.vertices <= FLOOR_VERTICES and header.blended_vertices <= FLOOR_BLENDED_VERTICES and header.images.size() <= FLOOR_IMAGES and not header.images.any(func(size: Vector2i) -> bool: return size.x * size.y > FLOOR_IMAGE_PIXELS)


static func texture_budget() -> int:
	return maxi(launch_memory - MEMORY_FLOOR, 0) / (Session.MAX_PLAYERS - 1)


## Godot reports none on Android.
static func available_memory() -> int:
	var counted := meminfo_available()
	return counted if counted >= 0 else int(OS.get_memory_info().get("available", 0))


## /proc/meminfo reports no length, so only a fixed-size read gets it. Android lets no Godot file open it.
static func meminfo_available() -> int:
	trace_import("memory")
	var lines := PackedStringArray()
	var f := FileAccess.open("/proc/meminfo", FileAccess.READ)
	if f != null:
		lines = f.get_buffer(1 << 16).get_string_from_utf8().split("\n")
	else:
		var java: JavaClass = JavaClassWrapper.wrap("java.io.RandomAccessFile")
		var file: Variant = java.call("RandomAccessFile", "/proc/meminfo", "r") if java != null else null
		while file != null:
			var line: Variant = file.call("readLine")
			if not line is String:
				file.call("close")
				break
			lines.append(line)
	for line in lines:
		if line.begins_with("MemAvailable:"):
			return line.split(" ", false)[1].to_int() * 1024
	return -1


static func shrink_for(bytes: int, budget: int) -> int:
	var shrink := 1
	while bytes / (shrink * shrink) > budget and shrink < MAX_IMAGE_SIDE:
		shrink *= 2
	return shrink


## AvatarScene.pack builds the mip levels from the image this leaves.
static func scale_down(img: Image, shrink: int) -> void:
	if shrink > 1:
		img.resize(maxi(1, img.get_width() / shrink), maxi(1, img.get_height() / shrink), Image.INTERPOLATE_LANCZOS)


## The ways of drawing file `key` read as `look`, dearest first: as its creator made it, then plain, then its creator's
## fallback the same two ways. Each costs a headset what its own frames measure (Quality.admit).
static func ways(look: Worn, key: String, own := false) -> Array[Way]:
	var out: Array[Way] = []
	var seen := "#own" if own else ""
	for w: Worn in [look, look.fallback]:
		if w != null:
			out.append(Way.new(key + w.part + seen, w, false, own))
			out.append(Way.new(key + w.part + "#plain" + seen, w, true, own))
	return out


static func kind_of(way: Way) -> Kind:
	if way == null:
		return Kind.BODY
	return (Kind.OWN_PLAIN if way.plain else Kind.OWN) if way.own else (Kind.PLAIN if way.plain else Kind.WHOLE)


static func said(way: Way) -> String:
	if way == null:
		return "as a built-in body"
	return ("its creator's fallback" if way.worn.part == FALLBACK else "the file") + (" plain" if way.plain else " whole")


## A player's file drawn `way`; with none, a file the headset cannot afford in any way (Quality.admit) shows as a
## built-in body in its colour, as VRChat does. A built-in, `from` "", is drawn as it is.
static func drawn(look: Worn, tint: Color, from: String, way: Way, body := 0) -> Avatar:
	var a: Avatar
	if from == "":
		a = open(look, tint)
	elif way != null:
		a = open(way.worn, tint, from, way)
		a.stand_in = way.worn.part == FALLBACK
	else:
		a = open(built_in(body), look.colour, from)
		a.stand_in = true
	return a


## A file's bytes and its creator's fallback's (`FALLBACK`) appended, as one key travels: each a glTF binary, whose
## header holds its length.
static func split(bytes: PackedByteArray) -> Array[PackedByteArray]:
	var length := bytes.decode_u32(8) if bytes.size() >= 12 and bytes.slice(0, 4).get_string_from_ascii() == "glTF" else 0
	if length >= 12 and length < bytes.size():
		return [bytes.slice(0, length), bytes.slice(length)]
	return [bytes]


## Tens to hundreds of milliseconds, so a player's file is read on a worker thread: a model file, or a VRM through the
## core's importer. With `fallback`, a fallback appended to it is read after it, with the memory and texture share the
## file leaves, though never less than a figure's (FIGURE_TEXTURE_BYTES); the size floor covers the two together. Where
## the file itself is not read, its fallback is read alone and stands for it.
static func read(bytes: PackedByteArray, available := available_memory(), budget := texture_budget(), fallback := false) -> Worn:
	var parts := split(bytes)
	var look := _read(parts[0], available, budget, bytes.size() if fallback else parts[0].size())
	if parts.size() == 1 or not fallback:
		return look
	var left := available - (look.texture_bytes + parts[0].size() if look != null else 0)
	var back := _read(parts[1], left, maxi(budget - (look.texture_bytes if look != null else 0), FIGURE_TEXTURE_BYTES), bytes.size() if look != null else parts[1].size())
	if back != null:
		back.part = FALLBACK
	if look == null:
		return back
	look.fallback = back
	return look


static func _read(bytes: PackedByteArray, available: int, budget: int, together: int) -> Worn:
	var held := [0]
	var hold := func(header: AvatarImport.Header) -> bool:
		var need := needs(header, budget)
		_reading_lock.lock()
		var room: int = available - _reading + held[0]
		var admitted := within_floors(header, together) or need + READ_LOW <= room
		if admitted:
			_reading += need - held[0]
			held[0] = need
		_reading_lock.unlock()
		if not admitted:
			print("avatar: refused: %.1f MB needs %.0f MB of memory to read, %.0f MB is available" % [bytes.size() / 1048576.0, (need + READ_LOW) / 1048576.0, room / 1048576.0])
		return admitted
	# Its lengths first, since parsing the JSON is itself most of a small file's read.
	if not hold.call(AvatarImport.Header.new(bytes)):
		return null
	var start := Time.get_ticks_usec()
	BaseMaterial3D.hold_changes()
	var look := _look_of(bytes, hold, budget)
	BaseMaterial3D.make_held_changes()
	_reading_lock.lock()
	_reading -= held[0]
	_reading_lock.unlock()
	if look != null:
		print("avatar: read %.1f MB in %d ms" % [bytes.size() / 1048576.0, (Time.get_ticks_usec() - start) / 1000])
	return look


static func _look_of(bytes: PackedByteArray, hold: Callable, budget: int) -> Worn:
	trace_import("convert")
	var header := AvatarImport.header(bytes)
	var images := header.images
	if header.refused != "":
		print("avatar: refused: " + header.refused)
		return null
	if images.any(func(size: Vector2i) -> bool: return maxi(size.x, size.y) > MAX_IMAGE_SIDE):
		print("avatar: refused: an image wider than %d" % MAX_IMAGE_SIDE)
		return null
	if AvatarImport.pixels(images) > MAX_DECODE_PIXELS:
		print("avatar: refused: %d Mpx of images, past %d" % [AvatarImport.pixels(images) / 1000000, MAX_DECODE_PIXELS / 1000000])
		return null
	if not hold.call(header):
		return null
	var model: Variant = AvatarModel.read(bytes)
	if model is String:
		print("avatar: refused: " + model)
		return null
	var held := whole_textures(images)
	var shrink := shrink_for(held, budget)
	var decoded := [0]
	# Each image decoded must be the one measured in its place, or the memory held would be another file's.
	var fits := func(size: Vector2i) -> bool:
		decoded[0] += 1
		return decoded[0] <= images.size() and size == images[decoded[0] - 1]
	var state := AvatarImport.state(fits, func(img: Image) -> void: scale_down(img, shrink))
	trace_import("pack")
	var packed := AvatarImport.pack(model, state)
	(model as AvatarModel).release_file()
	var why: String = packed.get("error", AvatarImport.refused(state))
	if why != "":
		print("avatar: refused: " + why)
		return null
	var look := Worn.new()
	look.packed = packed
	look.texture_bytes = held / (shrink * shrink)
	look.colour = state.get_additional_data(&"avatar_colour")
	var json: Dictionary = packed.json
	var hips: Variant = json.get("humanoid", {}).get("bones", {}).get("Hips")
	var skeleton: NodePath = packed.skeletons[int(hips.node)] if hips is Dictionary else NodePath()
	for b: String in json.get("humanoid", {}).get("bones", {}):
		var node := int(json.humanoid.bones[b].node)
		if not skeleton.is_empty() and packed.skeletons[node] == skeleton:
			look.humanoid[b[0].to_lower() + b.substr(1)] = node
	var missing := NEEDS.filter(func(b: String) -> bool: return not look.humanoid.has(b))
	if not missing.is_empty():
		print("avatar: refused: no %s bone on its skeleton" % ", ".join(missing))
		return null
	look.reads_audio_link = range((json.get("materials", []) as Array).size()).any(func(i: int) -> bool: return (model as AvatarModel).audio_link(i) != null)
	var evaluator: Variant = AvatarEvaluator.create(packed.model)
	if evaluator is String:
		print("avatar: refused: " + evaluator)
		return null
	var descriptor: Variant = json.get("descriptor")
	if descriptor is Dictionary:
		var v: Array = descriptor.viewPosition
		look.eye = Vector3(v[0], v[1], v[2])
	else:
		var root := (packed.scene as PackedScene).instantiate() as Node3D
		var rig := root.get_node(skeleton) as Skeleton3D
		look.eye = Meshes.relative(rig, root) * rig.get_bone_global_rest(rig.find_bone(packed.bones[look.humanoid.head])).origin + EYES_OVER_HEAD
		root.free()
	return look


## `playing` unless its evaluator is to replay a recording, which plays its first frame and has every frame drawn as recorded.
static func open(look: Worn, tint: Color, from := "", way: Way = null, playing := true) -> Avatar:
	var a := look.take(kind_of(way)) if playing else _figure(look.packed, look.humanoid, look.eye, kind_of(way), false)
	a.source = from
	a.worn = look
	a.way = way
	a.tint = tint
	for m in a._tints:
		m.albedo_color = tint
	a._restyler.behind = playing
	if look.reads_audio_link:
		a.add_to_group(AudioLink.READERS)
	return a


## Tens of milliseconds to seconds, so a figure to be drawn between two frames is built on a worker (`Worn.ready`): a read's
## `packed` and `humanoid` fitted to the game's body, its eyes at `eye_at`, and, if `playing`, evaluated.
static func _figure(packed: Dictionary, humanoid: Dictionary, eye_at: Vector3, kind: Kind, playing := true) -> Avatar:
	var instance := AvatarScene.instance(packed)
	var a := Avatar.new()
	a._kind = kind
	a._packed = packed
	a._model = instance.root
	a.evaluator = instance.evaluator
	a._restyler = instance.restyler
	a.add_child(a._model)
	a._skeleton = a._model.get_node(packed.skeletons[humanoid.hips])
	a._skeleton.reset_bone_poses()
	a._skeleton_frame = Meshes.relative(a._skeleton, a._model)
	var at := a._skeleton_frame
	for b: String in humanoid:
		var j := Joint.new()
		j.node = humanoid[b]
		j.bone = a._skeleton.find_bone(packed.bones[j.node])
		j.rest = at * a._skeleton.get_bone_global_rest(j.bone)
		j.at = j.rest
		a._joints[b] = j
	var hips: Joint = a._joints.hips
	a._root_frame = hips.rest * a.evaluator.space(hips.node).affine_inverse()
	var top_node := hips.node
	while a.evaluator.parent(top_node) >= 0:
		top_node = a.evaluator.parent(top_node)
	a._hips = hips
	a._head = a._joints.head
	a.eye_height = eye_at.y
	a._eyes = a._eye_rotations()
	var names: Array[String] = []
	for b in BODY:
		if a._joints.has(b):
			names.append(b)
			a._body.append(a._joints[b])
			a._body_parent.append(names.find(a._parent_of(b)) if b != "hips" else -1)
	a._head_parent = names.find(a._parent_of("head"))
	for p in Posture.poses:
		a._turns.append(names.map(func(b: String) -> Quaternion: return p.turns.get(b, Quaternion.IDENTITY)))
		a._upper_turns.append(["leftUpperArm", "rightUpperArm"].map(func(b: String) -> Variant: return p.turns.get(b)))
	for k in Posture.poses.size():
		a._alone.append(a._blend([k], [Quaternion.IDENTITY], PackedFloat32Array()))
	var placed: Array[Joint] = a._body.duplicate()
	placed.append(a._head)
	var node_of := {}
	for n in (packed.bones as PackedStringArray).size():
		if packed.skeletons[n] == packed.skeletons[humanoid.hips]:
			node_of[packed.bones[n]] = n
	for top: int in a._skeleton.get_parentless_bones():
		if top != a._hips.bone:
			var j := Joint.new()
			j.bone = top
			j.node = node_of.get(a._skeleton.get_bone_name(top), -1)
			j.rest = at * a._skeleton.get_bone_global_rest(top)
			j.at = j.rest
			a._find_base(j, [])
			a._tops.append(j)
	placed.append_array(a._tops)
	var behind := 0.0
	for j: Joint in [hips] + a._tops:
		if j.node == top_node:
			a._root_joint = j
	for s in 2:
		var side: String = ["left", "right"][s]
		var hand: Joint = a._joints[side + "Hand"]
		var from_bone: Joint = a._joints.get(side + "LowerArm", a._joints.get(side + "UpperArm"))
		var along := a._facing * (hand.rest.origin - from_bone.rest.origin) if from_bone else Vector3(1 - 2 * s, 0, 0)
		var limbed := a._joints.has(side + "UpperArm") and a._joints.has(side + "LowerArm")
		# The arm's bend is solved in the body's frame, so the body's turn cancels from its binds.
		var arm := Arm.new(a._joints[side + "UpperArm"] if limbed else null, a._joints[side + "LowerArm"] if limbed else null, hand, a._facing, Vector3.BACK)
		# A hand holding a controller points along it, palm inward; at rest it points along its arm.
		var held := _frame(Vector3.FORWARD, Vector3(signf(along.x), 0, 0) * -1.0) * _frame(along, a._facing * a._palm(side)).transposed()
		arm.grip = held * a._facing * hand.rest.basis
		var knuckle: Joint = a._joints.get(side + "MiddleProximal")
		if knuckle:
			arm.palm = hand.rest.affine_inverse() * hand.rest.origin.lerp(knuckle.rest.origin, 0.5)
		if limbed:
			arm.bend = ELBOW * Vector3(signf((a._facing * (hand.rest.origin - arm.upper.rest.origin)).x), 1, 1)
			placed.append_array([arm.upper, arm.lower])
		placed.append(hand)
		a._arms.append(arm)
		if limbed:
			behind = maxf(behind, (a._facing * (arm.upper.rest.origin - eye_at)).z - SHOULDERS_BEHIND * a.eye_height)
		var leg_bones: Array = [side + "UpperLeg", side + "LowerLeg", side + "Foot"].map(func(n: String) -> Joint: return a._joints.get(n))
		if not leg_bones.has(null):
			var leg := Leg.new(leg_bones[0], leg_bones[1], leg_bones[2], a._facing, Vector3.FORWARD)
			leg.place = a._facing * (leg.end.rest.origin - a._hips.rest.origin) * Vector3(1, 0, 1)
			leg.ankle = leg.end.rest.origin.y
			var toes: Joint = a._joints.get(side + "Toes")
			leg.toe = a._facing * (toes.rest.origin - leg.end.rest.origin) if toes else Vector3(0, -leg.ankle, -Gait.SOLE_LEGS.y * (leg.upper_length + leg.lower_length))
			placed.append_array(leg_bones)
			a._legs.append(leg)
	var eyes := Transform3D(a._facing, eye_at + a._facing.inverse() * Vector3(0, 0, behind))
	a._eye_to_head = eyes.affine_inverse() * a._head.rest
	a._neck = eyes * (Torso.NECK * a.eye_height / Rig.EYE)
	a._bend_at = a._neck if a._arms.any(func(arm: Arm) -> bool: return arm.upper == null) else (a._arms[0].upper.rest.origin + a._arms[1].upper.rest.origin) * 0.5
	if behind > 0.0:
		Metrics.note.call_deferred("avatar: shoulders %.0f mm behind the eyes, the body stood %.0f mm forward" % [1000.0 * (behind + SHOULDERS_BEHIND * a.eye_height), 1000.0 * behind])
	for s in 2:
		a._fingers[s] = a._finger_bones(["left", "right"][s])
		for b: Array in a._fingers[s]:
			a._turn(b[0], b[5], b[1])
	if a._legs.size() == 2:
		a.gait = Gait.new(a._legs[0].upper_length + a._legs[0].lower_length, a._hips.rest.origin.y)
	for j: Joint in a._joints.values():
		a._find_base(j, placed)
	a._dress(a._model)
	PhotoStyle.carve(a._model)
	if not packed.json.get("menu", {}).get("controls", []).is_empty():
		a.menu = AvatarMenu.new(packed.json, a.evaluator, packed.textures)
	var own := kind in [Kind.OWN, Kind.OWN_PLAIN]
	if own:
		a._find_headless()
	# Its animator sets out from its first frame, which a body, worn by either, first knows its wearer in.
	if playing and kind != Kind.BODY:
		a.evaluator.set_builtin("IsLocal", float(own))
		# Its first step is the one that changes most. A wearer's goes on to where `Rig.wear` and `Rig.redraw` bring it.
		for dt: float in [0.0, RESTART_S, RESTART_S] if own else [0.0, 1.0 / Budget.REFRESH_HZ]:
			a.evaluate(dt)
		a._evaluated = false
		a.restart = true
	return a


func _finger_bones(side: String) -> Array:
	var out := []
	for f in FINGERS.size():
		var names: Array = (FINGERS[f] as Array).filter(func(n: String) -> bool: return _joints.has(side + n))
		if names.size() < 2:
			continue
		var along: Vector3 = _joints[side + names[-1]].rest.origin - _joints[side + names[0]].rest.origin
		var axis := along.cross(_palm(side) if f > 0 else _across(side) + _palm(side) * 0.5).normalized()
		if not axis.is_finite() or axis.is_zero_approx():
			continue
		for n: String in names:
			var j: Joint = _joints[side + n]
			out.append([j.bone, _skeleton.get_bone_rest(j.bone).basis.get_rotation_quaternion(), (j.rest.basis.orthonormalized().inverse() * axis).normalized(), BENDS[f][FINGERS[f].find(n)], f, j.node])
	return out


func _across(side: String) -> Vector3:
	if not (_joints.has(side + "IndexProximal") and _joints.has(side + "LittleProximal")):
		return Vector3.DOWN
	return (_joints[side + "LittleProximal"].rest.origin - _joints[side + "IndexProximal"].rest.origin).normalized()


## The way the hand's palm faces at rest, from its arm and the knuckles across it; down where it has no fingers.
func _palm(side: String) -> Vector3:
	var hand: Joint = _joints[side + "Hand"]
	var from_bone: Joint = _joints.get(side + "LowerArm", _joints.get(side + "UpperArm"))
	if from_bone == null or not (_joints.has(side + "IndexProximal") and _joints.has(side + "LittleProximal")):
		return Vector3.DOWN
	var palm := (hand.rest.origin - from_bone.rest.origin).cross(_across(side)) * (1.0 if side == "right" else -1.0)
	return palm.normalized() if palm.length() > 1e-6 else Vector3.DOWN


## 0 straight to 1 closed; the left hand's thumb to little, then the right's (`Hand.curls`).
func curl(by: PackedFloat32Array, tracked := 3) -> void:
	if by == curls and tracked == _tracked_hands:
		return
	_tracked_hands = tracked
	curls = by.duplicate()
	for s in 2:
		var gesture := HandShape.gesture(by, s * 5) if tracked & (1 << s) else 0
		var key := "GestureLeft" if s == 0 else "GestureRight"
		evaluator.set_builtin(key, gesture)
		evaluator.set_builtin(key + "Weight", by[s * 5 + 1] if gesture == 1 else float(gesture != 0))
		for b: Array in _fingers[s]:
			_turn(b[0], b[5], (b[1] as Quaternion) * Quaternion(b[2], b[3] * by[s * 5 + b[4]]))


func _turn(bone_at: int, node: int, to: Quaternion) -> void:
	var rest := _skeleton.get_bone_rest(bone_at)
	_turned[bone_at] = [node, Transform3D(Basis(to).scaled_local(rest.basis.get_scale()), rest.origin)]


func tracking(hands_mask: int, vr: bool, away: bool) -> void:
	evaluator.set_builtin("VRMode", float(vr))
	# A desktop humanoid also uses type 3. An incomplete XR pose is still initializing.
	evaluator.set_builtin("TrackingType", 3 if not vr or hands_mask == 3 else 0)
	evaluator.set_builtin("AFK", float(away))


func speak(viseme: int, voice: float) -> void:
	evaluator.set_builtin("Viseme", viseme)
	evaluator.set_builtin("Voice", voice)


func _parent_of(b: String) -> String:
	var p: String = PARENT[b]
	while not _joints.has(p):
		p = PARENT[p]
	return p


## A pose places the joints parents first, so each one's base is already where this pose puts it.
func _find_base(j: Joint, placed: Array[Joint]) -> void:
	var b := _skeleton.get_bone_parent(j.bone)
	var t := Transform3D.IDENTITY
	while b >= 0:
		for p in placed:
			if p.bone == b:
				j.base = p
				j.offset = t
				return
		t = _skeleton.get_bone_rest(b) * t
		b = _skeleton.get_bone_parent(b)
	j.offset = Meshes.relative(_skeleton, _model) * t


static func _frame(along: Vector3, toward: Vector3) -> Basis:
	var x := along.normalized()
	var y := (toward - x * toward.dot(x)).normalized()
	return Basis(x, y, x.cross(y))


static func _frame_of(j: Joint) -> Transform3D:
	return j.base.at * j.offset if j.base else j.offset


func _get_joint(j: Joint) -> Transform3D:
	return _frame_of(j) * _skeleton.get_bone_pose(j.bone)


func _turn_tops(head: Vector3, body: Basis) -> void:
	var at := head - body * _head.rest.origin
	var floor_y := _feet_floor()
	if is_finite(floor_y):
		at.y = floor_y
	for j in _tops:
		_place(j, Transform3D(body, at) * j.rest)


func _place(j: Joint, xform: Transform3D) -> void:
	_skeleton.set_bone_pose(j.bone, _frame_of(j).affine_inverse() * xform)
	j.at = xform
	_placed[j] = true


func bone(name: String) -> Transform3D:
	return global_transform * _get_joint(_joints[name])


## Layers it for its wearer: the eyes see it headless, and cameras and mirrors whole. The meshes only the eyes see.
func layer_for_wearer() -> Array[MeshInstance3D]:
	if not _kind in [Kind.OWN, Kind.OWN_PLAIN]:
		_find_headless()
	for v: VisualInstance3D in find_children("*", "VisualInstance3D", true, false):
		v.layers = Quality.SELF_LAYER
	for mi in _swaying:
		mi.layers = Quality.PEOPLE_LAYER | Quality.SELF_LAYER
	var seen: Array[MeshInstance3D] = []
	for mi: MeshInstance3D in _headless:
		_headless[mi].layers = Quality.EYES_LAYER
		mi.add_sibling(_headless[mi])
		seen.append(_headless[mi])
	_headless.clear()
	for p in body_particles():
		p.layers |= Quality.EYES_LAYER
	return seen


## For the wearer's eyes: every vertex the head moves is drawn at the eyes, so what joins it to the body is seen edge
## on. Swaying meshes are left out: the eyes already see them.
func _find_headless() -> void:
	var head := {}
	for b in _skeleton.get_bone_count():
		var up := b
		while up >= 0 and up != _head.bone:
			up = _skeleton.get_bone_parent(up)
		if up >= 0:
			head[b] = true
	_swaying = swaying()
	for mi: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		if not mi.visible or mi.skin == null or mi.get_node_or_null(mi.skeleton) != _skeleton or mi in _swaying:
			continue
		var skin: Skin = mi.skin.duplicate()
		for i in skin.get_bind_count():
			if head.has(Meshes.bind_bone(skin, i, _skeleton)):
				skin.set_bind_bone(i, _head.bone)
				skin.set_bind_name(i, _skeleton.get_bone_name(_head.bone))
				skin.set_bind_pose(i, Transform3D(GONE, _eye_to_head.affine_inverse().origin))
		_headless[mi] = _copy(mi, skin)


## Not by `Node.duplicate`, which has the renderer list the instance's shader parameters: off the render thread the list is
## gone before it is written.
func _copy(mi: MeshInstance3D, skin: Skin) -> MeshInstance3D:
	var copy := MeshInstance3D.new()
	copy.transform = mi.transform
	copy.mesh = mi.mesh
	copy.skin = skin
	copy.skeleton = mi.skeleton
	copy.cast_shadow = mi.cast_shadow
	for i in mi.get_surface_override_material_count():
		copy.set_surface_override_material(i, mi.get_surface_override_material(i))
	for i in mi.get_blend_shape_count():
		copy.set_blend_shape_value(i, mi.get_blend_shape_value(i))
	var space: Variant = _packed.spaces.get(_model.get_path_to(mi))
	if space is Transform3D:
		for row in 3:
			copy.set_instance_shader_parameter(["root_space_x", "root_space_y", "root_space_z"][row], Vector4(space.basis.x[row], space.basis.y[row], space.basis.z[row], space.origin[row]))
	return copy


## Each particle system's multimesh with the model node it emits from.
func particles() -> Array:
	var out := []
	for i in (_packed.json.get("particleSystems", []) as Array).size():
		var drawn := _model.get_node_or_null("particles %d" % i) as MultiMeshInstance3D
		if drawn != null:
			out.append([drawn, int(evaluator.particle_look(i).node)])
	return out


## Those off its head, which its wearer's eyes see with its body.
func body_particles() -> Array[MultiMeshInstance3D]:
	var out: Array[MultiMeshInstance3D] = []
	for p: Array in particles():
		if not on_head(p[1]):
			out.append(p[0])
	return out


## Whether `node` is the head or moves with it.
func on_head(node: int) -> bool:
	while node >= 0 and node != _head.node:
		node = evaluator.parent(node)
	return node >= 0


func swaying() -> Array[MeshInstance3D]:
	var swings := {}
	for p in physbone_count():
		for n in evaluator.physbone_bones(p):
			swings[_packed.bones[n]] = true
	swings.erase("")
	var out: Array[MeshInstance3D] = []
	for mi: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		if mi.skin and mi.skin.get_bind_count() > 0 and mi.get_node_or_null(mi.skeleton) == _skeleton and range(mi.skin.get_bind_count()).map(func(i: int) -> int: return Meshes.bind_bone(mi.skin, i, _skeleton)).all(func(b: int) -> bool: return b >= 0 and swings.has(_skeleton.get_bone_name(b))):
			out.append(mi)
	return out


## Only the meshes of another player's file drawn whole cast a shadow (Way): the shadow pass draws them again, which its price
## then holds. The model records no renderer's own shadow setting, and particles cast none.
func _dress(n: Node) -> void:
	var plain := _kind in [Kind.PLAIN, Kind.OWN_PLAIN]
	if n is VisualInstance3D:
		(n as VisualInstance3D).layers = Quality.PEOPLE_LAYER
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _kind == Kind.WHOLE and n is MeshInstance3D else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if n is MeshInstance3D:
		var mi: MeshInstance3D = n
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i)
			if m is StandardMaterial3D and m.resource_name.begins_with("tint"):
				var t: StandardMaterial3D = m.duplicate()
				_tints.append(t)
				mi.set_surface_override_material(i, t)
			elif plain and m is BaseMaterial3D:
				# The instance's own materials are its renderers' overrides, which the core restyles in place.
				if mi.get_surface_override_material(i) != m:
					m = m.duplicate()
					mi.set_surface_override_material(i, m)
				AvatarImport.plain(m)
	for c in n.get_children():
		_dress(c)


## In this node's space, hands as Hand.body, `toward` in the eyes' frame; every player solves the rest alike from the
## same streamed pose.
func pose(at: Transform3D, l: Transform3D, r: Transform3D, toward := Vector3.FORWARD) -> void:
	_placed.clear()
	eyes = at
	hands[0] = l
	hands[1] = r
	look = toward
	torso = Torso.follow(torso, at, [(l * palms[0]).origin, (r * palms[1]).origin], eye_height / Rig.EYE)
	if ground.is_valid():
		posture.update(at, l.origin, r.origin, _floor, get_process_delta_time(), eye_height / Rig.EYE)
	evaluator.set_builtin("Seated", float(Posture.poses[posture.target].name.begins_with("sitting")))
	var turn := Basis(Vector3.UP, torso)
	var head := at * _eye_to_head
	var poles: Array[Vector3] = [turn * _arms[0].bend, turn * _arms[1].bend]
	if posture.weights[Posture.STANDING] == 1.0:
		_stand_up(at, at * (Torso.NECK * eye_height / Rig.EYE), turn)
	else:
		poles = _lie(head)
	_place(_head, head)
	_look()
	for s in 2:
		var arm := _arms[s]
		var grip := arm.wrist(hands[s] * palms[s])
		if arm.upper:
			_bend(arm, grip.origin, poles[s])
		_place(arm.end, grip)


func _stand_up(at: Transform3D, neck: Vector3, turn: Basis) -> void:
	if _settled != -2:
		for j in _body:
			_skeleton.set_bone_pose(j.bone, _skeleton.get_bone_rest(j.bone))
		_settled = -2
	var body := turn * _facing
	var floor_y := _feet_floor()
	var down := asin(clampf(at.basis.z.normalized().y, -1.0, 1.0))
	var crouch := clampf(1.0 - (neck.y - floor_y) / _neck.y, 0.0, 1.0) if is_finite(floor_y) else 0.0
	var bent := Basis(turn * Vector3.RIGHT, -minf(BEND * maxf(down - LOOK, 0.0) + CROUCH_BEND * crouch, MAX_BEND))
	var upright := Transform3D(body, neck - body * _neck)
	var model := Transform3D(bent * body, upright * _bend_at - bent * body * _bend_at)
	var head := (at * _eye_to_head).origin
	_turn_tops(head, body)
	_place(_hips, model * _hips.rest)
	for j in _body.slice(1):
		j.at = _get_joint(j)
	if _joints.has("neck"):
		var root: Joint = _joints.neck
		var rest := model * root.rest
		var from := model.basis * (_head.rest.origin - root.rest.origin)
		_place(root, Transform3D(Basis(Quaternion(from.normalized(), (head - rest.origin).normalized())) * rest.basis, rest.origin))
	if gait:
		_stand(model, upright, turn)


## Returns each arm's elbow pole.
func _lie(head: Transform3D) -> Array[Vector3]:
	var shown: Array[int] = []
	var yaws: Array[Quaternion] = []
	for k in posture.weights.size():
		if posture.weights[k] > 0.0:
			shown.append(k)
			yaws.append(Quaternion(Vector3.UP, torso if k == Posture.STANDING else posture.yaws[k]))
	var lone := shown.size() == 1
	var body: Array[Transform3D] = _alone[shown[0]] if lone else _blend(shown, yaws, posture.weights)
	var frame := Transform3D(Basis(yaws[0]) if lone else Basis.IDENTITY, Vector3.ZERO)
	frame.origin = head.origin - frame.basis * body[-1].origin
	var turned := Quaternion.IDENTITY
	var weighed := 0.0
	for n in shown.size():
		var w: float = posture.weights[shown[n]]
		turned = turned.slerp(yaws[n], w / (weighed + w))
		weighed += w
	_turn_tops(head.origin, Basis(turned) * _facing)
	for i in _body.size():
		_place(_body[i], frame * body[i])
	_settled = shown[0] if lone else -1
	var poles: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	for s in 2:
		var arm := _arms[s]
		if not arm.upper:
			continue
		for n in shown.size():
			var elbow := yaws[n] * arm.bend.normalized()
			var upper: Variant = _upper_turns[shown[n]][s]
			if upper != null:
				elbow = elbow * ELBOW_HINT + yaws[n] * (upper as Quaternion) * (_facing * (arm.lower.rest.origin - arm.upper.rest.origin)).normalized()
			poles[s] += elbow * posture.weights[shown[n]]
	return poles


## Hips at the origin; the last is where the neck carries the head.
func _blend(shown: Array[int], yaws: Array[Quaternion], weights: PackedFloat32Array) -> Array[Transform3D]:
	var turns: Array[Quaternion] = []
	turns.resize(_body.size())
	var out: Array[Transform3D] = []
	out.resize(_body.size() + 1)
	for i in _body.size():
		var q := yaws[0] * (_turns[shown[0]][i] as Quaternion)
		if shown.size() > 1:
			q *= weights[shown[0]]
			for n in range(1, shown.size()):
				var more := yaws[n] * (_turns[shown[n]][i] as Quaternion)
				q += more * (weights[shown[n]] * signf(more.dot(q)))
			q = q.normalized()
		turns[i] = q
		var p := _body_parent[i]
		var at := Vector3.ZERO if p < 0 else out[p].origin + turns[p] * (_facing * (_body[i].rest.origin - _body[p].rest.origin))
		out[i] = Transform3D(Basis(q) * _facing * _body[i].rest.basis, at)
	out[-1] = Transform3D(Basis.IDENTITY, out[_head_parent].origin + turns[_head_parent] * (_facing * (_head.rest.origin - _body[_head_parent].rest.origin)))
	return out


## `side` 0 left, 1 right; until the next `pose`.
func fold(side: int) -> void:
	var at := _get_joint(_arms[side].end)
	_place(_arms[side].end, Transform3D(at.basis.scaled_local(Vector3.ONE * 0.001), at.origin))


func folded(side: int) -> bool:
	return _get_joint(_arms[side].end).basis.get_scale().x < 0.01


## An arm too short still puts its hand on the controller, where held things are; the forearm's skin stretches after it.
func _bend(limb: Limb, to: Vector3, pole: Vector3) -> Vector3:
	var root := _frame_of(limb.upper) * _skeleton.get_bone_rest(limb.upper.bone).origin
	var a := limb.upper_length
	var b := limb.lower_length
	var reach := to - root
	var c := clampf(reach.length(), absf(a - b) + 0.001, a + b - 0.0001)
	var u := reach.normalized() if reach.length() > 0.001 else pole.normalized()
	var p := (pole - u * pole.dot(u)).normalized()
	var cos_a := (a * a + c * c - b * b) / (2.0 * a * c)
	var middle := root + u * a * cos_a + p * a * sqrt(maxf(0.0, 1.0 - cos_a * cos_a))
	var end := root + u * c
	_place(limb.upper, Transform3D(_frame(middle - root, p) * limb.upper_bind, root))
	_place(limb.lower, Transform3D(_frame(end - middle, p) * limb.lower_bind, middle))
	return end


## The centre of mass is the upright body's, so one bending keeps its balance, knees forward as its hips go back.
func _stand(model: Transform3D, upright: Transform3D, turn: Basis) -> void:
	var places: Array[Vector3] = []
	for leg in _legs:
		places.append(turn * leg.place)
	gait.update(_hips.at.origin, upright * _hips.rest.origin.lerp(_head.rest.origin, CENTER), torso, places, _floor, _unposed)
	_unposed = 0.0
	for s in 2:
		var leg := _legs[s]
		var foot := gait.feet[s]
		if not foot.down:
			for j: Joint in [leg.upper, leg.lower, leg.end]:
				_place(j, model * j.rest)
			continue
		var yaw := Basis(Vector3.UP, foot.yaw)
		var ankle := foot.at + Vector3.UP * leg.ankle
		var reached := _bend(leg, ankle, yaw * leg.bend)
		if reached.distance_to(ankle) < STRETCH * gait.leg:
			reached = ankle
		var toe := yaw * leg.toe
		var across := yaw * Vector3.RIGHT
		var turns := (toe - across * toe.dot(across)).length()
		var under := _floor(reached + toe)
		var tilt := Basis.IDENTITY
		if foot.t < 0.0 and is_finite(under) and turns > 0.01:
			var rise := asin(clampf((under + leg.ankle + toe.y - reached.y) / turns, -1.0, 1.0)) - asin(toe.y / turns)
			tilt = Basis(across, clampf(rise, -TOES_DOWN, TOES_UP))
		_place(leg.end, Transform3D(tilt * yaw * _facing * leg.end.rest.basis, reached))


## -INF where nothing stands under it.
func _floor(p: Vector3) -> float:
	if not ground.is_valid():
		return 0.0
	var to := global_transform if is_inside_tree() else transform
	var w := to * p
	return (to.affine_inverse() * Vector3(w.x, ground.call(w), w.z)).y


func _feet_floor() -> float:
	var y := NAN
	for f in gait.feet if gait else []:
		if f.down and f.t < 0.0:
			y = f.at.y if is_nan(y) else minf(y, f.at.y)
	return y


func stand() -> void:
	var at := Transform3D(Basis.IDENTITY, Vector3(0, eye_height, 0))
	pose(at, at * AT_SIDES[0], at * AT_SIDES[1])


## Each eye as [joint, straight, left, right, up, down] in its bone's local rotations, from the descriptor; none
## without its eye bones.
func _eye_rotations() -> Array:
	var eyes: Variant = _packed.json.get("descriptor", {}).get("eyes", {}).get("look")
	var out := []
	if not eyes is Dictionary:
		return out
	for s in 2:
		var side: String = ["left", "right"][s]
		var node: Variant = eyes.get(side + "Eye")
		var joint: Joint = _joints.get(side + "Eye")
		if node == null or joint == null or int(node) != joint.node:
			return []
		var turns := [joint]
		for way: String in ["straight", "left", "right", "up", "down"]:
			var q: Array = eyes[way][side]
			turns.append(Quaternion(q[0], q[1], q[2], q[3]).normalized())
		out.append(turns)
	return out


## Each eye turns toward `look`, in the eyes' frame, as far as its descriptor's rotations allow.
func _look() -> void:
	var yaw := atan2(look.x, -look.z) if look.x != 0.0 or look.z != 0.0 else 0.0
	var pitch := atan2(look.y, Vector2(look.x, look.z).length())
	# Expression gaze has no bone angles. Positive X in the descriptor is the avatar's left.
	var limits := Vector2.ZERO
	for e: Array in _eyes:
		var straight: Quaternion = e[1]
		var side: Quaternion = straight.inverse() * (e[2] if yaw < 0.0 else e[3])
		var tilt: Quaternion = straight.inverse() * (e[4] if pitch > 0.0 else e[5])
		limits = limits.max(Vector2(side.get_angle(), tilt.get_angle()))
		var h := clampf(absf(yaw) / maxf(side.get_angle(), 1e-3), 0.0, 1.0)
		var v := clampf(absf(pitch) / maxf(tilt.get_angle(), 1e-3), 0.0, 1.0)
		var j: Joint = e[0]
		_turn(j.bone, j.node, straight * Quaternion.IDENTITY.slerp(side, h) * Quaternion.IDENTITY.slerp(tilt, v))
	_gaze.x = clampf(-yaw / (limits.x if limits.x > 0.001 else Gaze.GLANCE), -1.0, 1.0)
	_gaze.y = clampf(pitch / (limits.y if limits.y > 0.001 else Gaze.GLANCE), -1.0, 1.0)


## After every node that poses avatars this frame.
func _init() -> void:
	process_priority = 100


## An avatar shown again starts from where it stands, not from where it was hidden.
func _notification(what: int) -> void:
	if what == NOTIFICATION_ENTER_TREE or what == NOTIFICATION_VISIBILITY_CHANGED:
		process_mode = Node.PROCESS_MODE_INHERIT if is_visible_in_tree() else Node.PROCESS_MODE_DISABLED
		_evaluated = _evaluated and is_visible_in_tree()
	elif what == NOTIFICATION_PREDELETE:
		for mi: MeshInstance3D in _headless:
			_headless[mi].free()


## Takes it from the scene and frees it on a worker.
func let_go() -> void:
	if get_parent() != null:
		get_parent().remove_child(self)
	if Wall.quitting:
		queue_free()
	else:
		Avatar._let_go([self])


## Frees what `held` holds, and what task `building` builds into `built`, on a worker: an avatar's nodes and a read's
## model take tens to hundreds of milliseconds.
static func _let_go(held: Array, building := -1, built: Array[Avatar] = []) -> void:
	if held.is_empty() and building < 0:
		return
	var g := Going.new()
	g.held = held
	g.built = built
	g.task = building
	g.frame = Engine.get_process_frames()
	# A worker cannot wait for a task older than its own, so what one lets go of is left to `reap`.
	if (Wall.quitting and OS.get_thread_caller_id() == OS.get_main_thread_id()) or Engine.get_main_loop() == null:
		g.finish()
		return
	_going_lock.lock()
	_going.append(g)
	_going_lock.unlock()


class Going:
	var held: Array
	var built: Array[Avatar]
	## Building `built`, then freeing them all; -1 between the two.
	var task: int
	var freeing := false
	var frame: int

	func free_all() -> void:
		for a: Variant in held + built:
			if a is Avatar:
				a.free()
		held.clear()
		built.clear()

	func finish() -> void:
		if task >= 0:
			WorkerThreadPool.wait_for_task_completion(task)
		free_all()

	## Whether it is all freed.
	func step() -> bool:
		if task >= 0 and WorkerThreadPool.is_task_completed(task):
			WorkerThreadPool.wait_for_task_completion(task)
			task = -1
			if freeing:
				return true
			frame = Engine.get_process_frames()
		# The frame it left the scene or was built in may have queued an update of its skeleton, which the next one runs.
		if task < 0 and Engine.get_process_frames() > frame:
			freeing = true
			task = WorkerThreadPool.add_task(free_all)
		return false


## Moves on what is being let go, `all` of it waited for.
static func reap(all := false) -> void:
	_going_lock.lock()
	var was := _going
	_going = []
	_going_lock.unlock()
	for g in was:
		if all:
			g.finish()
		elif not g.step():
			_going_lock.lock()
			_going.append(g)
			_going_lock.unlock()
	# A figure freed may let go of the read it was the last to wear.
	if all and not was.is_empty():
		reap(true)


## Posed or not, an avatar moves each frame: its animator plays and its PhysBones swing.
func _process(delta: float) -> void:
	_unposed += delta
	evaluate(delta)
	_processed = Engine.get_process_frames()


## A pose set after this frame's evaluation, as a cut's, reaches the scene before the frame is drawn.
func catch_up() -> void:
	if is_visible_in_tree() and _processed == Engine.get_process_frames():
		evaluate(0.0)


## The joints the game placed since the last `pose`, from where it placed them, the fingers and the eyes, into the core's frame.
func evaluate(delta: float) -> void:
	var start := Time.get_ticks_usec()
	_blink_time = fmod(_blink_time + delta, 4.0)
	evaluator.set_eyes(maxf(0.0, 1.0 - absf(_blink_time - 3.9) / 0.1), _gaze.x, _gaze.y)
	var root_pose := _skeleton.get_bone_pose(_root_joint.bone) if _root_joint else Transform3D()
	var root_placed := _root_joint != null and _placed.has(_root_joint)
	if root_placed:
		_root_frame = Transform3D(_root_joint.at.basis.orthonormalized(), _root_joint.at.origin)
	var into := _root_frame.affine_inverse()
	var nodes := PackedInt32Array()
	var at: Array[Transform3D] = []
	for j: Joint in _placed:
		if j.node >= 0 and j != _root_joint:
			nodes.append(j.node)
			at.append(into * j.at)
	var bones := PackedInt32Array()
	var bone_nodes := PackedInt32Array()
	for b: int in _turned:
		bones.append(b)
		bone_nodes.append(_turned[b][0])
	var root := _parts((global_transform if is_inside_tree() else transform) * _root_frame)
	var head := evaluator.space(_head.node)
	var dt := delta if _evaluated else 0.0
	var seen_from := [head.origin, head.basis.get_rotation_quaternion()]
	# A contact a restart brings it to is one it stands in, not one it struck at the speed of the move.
	for step: Array in [[0.0, 0.0], [RESTART_S, dt]] if restart and _begun else [[dt, dt]]:
		for b: int in _turned:
			_skeleton.set_bone_pose(b, _turned[b][1])
		evaluator.pose_all(nodes, at)
		evaluator.pose_bones(_skeleton, into * _skeleton_frame, bones, bone_nodes)
		run_frame(step[0], step[1], [root[0], root[1]], [], seen_from)
		if root_placed:
			_skeleton.set_bone_pose(_root_joint.bone, root_pose)
	restart = false
	_begun = true
	_evaluated = true
	var took := Time.get_ticks_usec() - start
	if is_inside_tree():
		core_us += took
	core_ms = took / 1000.0


## One core frame onto the scene, its dynamics `dt` and its animator `animator_dt` seconds on: the root's [position,
## rotation] in the world, each pose's [node, position, rotation, scale] in the core's root space, and the head's as
## the core's frame last left it. Parts, as given, reach the core.
func run_frame(dt: float, animator_dt: float, root: Array, poses: Array, head: Array) -> void:
	if not head.is_empty():
		evaluator.set_head_parts(head[0], head[1])
	for p: Array in poses:
		evaluator.pose_parts(p[0], p[1], p[2], p[3])
	evaluator.evaluate_parts(dt, animator_dt, root[0], root[1], others)
	evaluator.apply()
	if menu:
		menu.evaluated()


## As the extension decomposes a basis: scale as column lengths, a mirror's sign on the first, the rotation from the
## first two independent columns, so a hand folded to a thousandth still has its turn.
static func _parts(t: Transform3D) -> Array:
	var mirror := -1.0 if t.basis.determinant() < 0.0 else 1.0
	var cols: Array[Vector3] = [t.basis.x * mirror, t.basis.y, t.basis.z]
	var scale := Vector3(cols[0].length() * mirror, cols[1].length(), cols[2].length())
	for k in 3:
		var u := cols[k].normalized()
		var w := u.cross(cols[(k + 1) % 3]).normalized()
		if u.is_normalized() and w.is_normalized():
			var axes := [u, w.cross(u), w]
			return [t.origin, Basis(axes[(3 - k) % 3], axes[(4 - k) % 3], axes[(5 - k) % 3]).get_rotation_quaternion(), scale]
	return [t.origin, Quaternion.IDENTITY, scale]


## This avatar's hand colliders and body contact senders after its last frame, for the avatars around it.
func hands_of() -> AvatarHands:
	return evaluator.hands(player)


func physbone_count() -> int:
	return (_packed.json.get("physbones", []) as Array).size()


## Whether its grab filter lets the wearer, or with `other` another player, hold a PhysBone.
func grabbable(physbone: int, other: bool) -> bool:
	return bool(_packed.json.physbones[physbone].grabbing["allowOthers" if other else "allowSelf"])


func track_hand(side: int, shape: PackedVector4Array) -> void:
	if capsules[side].is_empty() and shape.is_empty():
		return
	capsules[side] = shape
	evaluator.track_hand(side == 1, shape)


## The root is anchored. Return the distance and movable node, plus the point of contact for a tracked grip.
func nearest_bone(physbone: int, shape: PackedVector4Array, reach: float) -> Array:
	var bones := evaluator.physbone_bones(physbone)
	var tracked := shape.size() > 2
	# Grip selection uses the component's base radius as clearance, bounded by the grip reach.
	var best := minf(reach, _packed.json.physbones[physbone].radius.value) if tracked else reach
	var hit := []
	for k in range(0, shape.size(), 2):
		var a := HandShape.point(shape, k)
		var axis := HandShape.point(shape, k + 1) - a
		for i in range(1, bones.size()):
			var offset := at_node(bones[i]) - a
			var t := clampf(offset.dot(axis) / axis.length_squared(), 0.0, 1.0) if axis.length_squared() > 0.0 else 0.0
			var distance := offset.distance_to(axis * t) - shape[k].w
			if distance < best:
				best = distance
				hit = [best, bones[i], k, t] if tracked else [best, bones[i]]
	return hit


## Each PhysBone `at` names follows the hand holding it, at its place in the world there; the core filters pose requests by the releasing player.
func grips(at: Dictionary) -> void:
	for physbone: int in _gripped.keys():
		if not at.has(physbone) or _gripped[physbone] != holders[physbone]:
			evaluator.release(physbone, pose_requests.has(physbone), _gripped[physbone][0] != player)
			_gripped.erase(physbone)
	for physbone: int in at:
		if not _gripped.has(physbone):
			var holder: Array = holders[physbone]
			if not evaluator.grab(physbone, holder[2], at[physbone], holder[0] != player):
				continue
			_gripped[physbone] = holder
		evaluator.hold(physbone, at[physbone])


## A PhysBone's last bone, in the world.
func tip(physbone: int) -> Vector3:
	var bones := evaluator.physbone_bones(physbone)
	return at_node(bones[-1]) if not bones.is_empty() else global_position


## A model node's place after the last frame, in the world.
func at_node(node: int) -> Vector3:
	return global_transform * _root_frame * evaluator.space(node).origin


## The fixture with each material record under a made-up shader no port covers, its saved properties kept so each of
## AvatarScene.nearest_port's rules takes one.
static func bespoke() -> PackedByteArray:
	var bytes := FileAccess.get_file_as_bytes(FIXTURE)
	var doc := Glb.json(bytes)
	var marks: Array[Array] = [
		[{"shader_master_label": {"float": 0}, "_LightingMode": {"float": 5}}, []],
		[{"_lilToonVersion": {"float": 45}}, []],
		[{}, ["_COLORCOLOR_ON"]],
		[{"shader_master_label": {"float": 0}, "_LightingType": {"float": 1}}, []],
		[{}, []],
	]
	var records: Array = doc.extensions.AW_avatar.materials
	for i in records.size():
		var record: Dictionary = records[i]
		var mark: Array = marks[i % marks.size()]
		record.shader = "unknown"
		record.shaderName = "Bench/Bespoke %d" % i
		(record.declared as Dictionary).merge(mark[0], true)
		record.keywords = (record.get("keywords", []) as Array) + mark[1]
	return Glb.pack(doc, Glb.bin(bytes))
