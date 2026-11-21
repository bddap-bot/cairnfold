class_name SessionWheel
extends RefCounted

const LEAVES := ["avatars", "friends", "gardens"]
const TAG_FONT := 48
const TAG_PIXEL := 0.00012
const PICTURE := 0.012
const GAP := 0.002
var session: Session
static var _ghost_mat: StandardMaterial3D


func _init(people: Session) -> void:
	session = people


func choices(leaf: String) -> Array:
	var out: Array = []
	if leaf == "avatars":
		for i in Avatar.BUILT_IN.size():
			out.append("avatar:%d" % i)
		var files := session.files.keys().filter(func(f: String) -> bool: return session.files[f].scene != null)
		files.sort()
		for f in files:
			out.append("file:" + f)
		if not session.me.steam():
			out.append("name")
		return out
	if leaf == "gardens":
		var shelf := session.world.shelf
		out.append("garden:%d" % shelf.current)
		if shelf.dir == "":
			return out
		for minutes: int in shelf.offered():
			out.append("backup:%d" % minutes)
		for id in shelf.gardens:
			if id != shelf.current:
				out.append("garden:%d" % id)
		if not shelf.full():
			out.append("new")
			for name: String in Shelf.STARTS:
				out.append("start:" + name)
		return out
	var keys := session.nearby.keys()
	if not session.visiting.is_empty() and not keys.has(_visited()):
		keys.append(_visited())
	keys.sort()
	out.append("home")
	for key in keys:
		out.append("join:" + key)
	return out


func start(leaf: String) -> int:
	if leaf == "gardens":
		return 0
	var at := _worn() if leaf == "avatars" else "home" if session.visiting.is_empty() else "join:" + _visited()
	return maxi(0, choices(leaf).find(at))


func _visited() -> String:
	return "%s:%d" % [session.visiting.address, session.visiting.port]


func activate(key: String) -> void:
	if key.begins_with("avatar:"):
		session.choose_avatar(key.trim_prefix("avatar:").to_int())
	elif key.begins_with("file:"):
		session.wear_file(key.trim_prefix("file:"))
	elif key == "name":
		session.me.pick()
	elif key == "home":
		session.go_home()
	elif key.begins_with("join:"):
		var garden: Dictionary = session.nearby.get(key.trim_prefix("join:"), {})
		if garden.get("joins", false):
			session.join(garden.address, garden.port)
	elif key == "new" or key.get_slice(":", 0) in ["backup", "garden", "start"]:
		_shelve(key)


## Takes shelf choice `key` off the shelf if it is a garden other than the one open; whether it did. Not while a
## garden is opening, which may still be keeping the one it left.
func take(key: String) -> bool:
	return key.begins_with("garden:") and session.world.idle() and session.world.shelf.take(key.get_slice(":", 1).to_int())


## Puts back the garden taken last; its choice, or "" when none was put back.
func put_back() -> String:
	var id := session.world.shelf.put_back()
	return "" if id < 0 else "garden:%d" % id


## Home first, so a garden picked while visiting opens in your own. A pick while a garden is still opening is let go:
## the shelf names the garden open only once it has.
func _shelve(key: String) -> void:
	var world := session.world
	var shelf := world.shelf
	var id := key.get_slice(":", 1).to_int()
	if not world.idle() or key.begins_with("garden:") and not id in shelf.gardens:
		return
	var snap: Variant = _snapshot(key)
	session.go_home()
	if not _whole(snap, key):
		return
	if key.begins_with("backup:"):
		world.return_to(snap)
	elif key.begins_with("garden:"):
		if id != shelf.current:
			world.go_to(id, snap)
	elif not shelf.full():
		world.go_to(shelf.fresh(), snap)


func _whole(snap: Variant, key: String) -> bool:
	var whole := session.world.readable(snap)
	if not whole:
		push_error("shelf: %s holds no garden this game can open" % key)
	return whole


## Of a shelf choice, the garden it opens; the current one as it stands.
func _snapshot(key: String) -> Variant:
	var world := session.world
	if key == "new":
		return {"format": world.format(), "seq": 0, "cmds": []}
	if key.begins_with("start:"):
		return Shelf.start(key.get_slice(":", 1), world.terrain, world.format())
	var id := key.get_slice(":", 1).to_int()
	if key.begins_with("backup:"):
		var at: int = world.shelf.offered().get(id, -1)
		return Shelf.read(world.shelf.backup_path(world.shelf.current, at)) if at >= 0 else null
	return world.snapshot() if id == world.shelf.current and session.visiting.is_empty() else Shelf.read(world.shelf.path(id)) if FileAccess.file_exists(world.shelf.path(id)) else {"format": world.format(), "seq": 0, "cmds": []}


## A wheel keeping its icons builds one again when this changes.
func signature(item: Variant) -> String:
	if not item is String:
		return ""
	var key: String = item
	if key == "avatars":
		return _worn() + " " + signature(_worn())
	if key == "friends":
		return " ".join(_behind_gate().map(func(k: String) -> String: return signature("join:" + k)))
	var shelf := session.world.shelf
	if key == "gardens":
		return signature("garden:%d" % shelf.current)
	if key.begins_with("garden:"):
		var id := key.get_slice(":", 1).to_int()
		return "%d %d" % [id, shelf.shown(session.world.seq) if id == shelf.current and session.visiting.is_empty() else shelf.seqs.get(id, -1)]
	if key.begins_with("backup:"):
		return str(shelf.offered().get(key.get_slice(":", 1).to_int(), -1))
	if key.begins_with("avatar:"):
		return str([session.colour, ""])
	if key.begins_with("file:"):
		return str([session.colour, _file(key).get("key", "")])
	if key == "name":
		return str([session.avatar, session.colour, _tag(key)])
	if key.begins_with("join:"):
		var tag := key.trim_prefix("join:")
		var garden: Dictionary = session.nearby.get(tag, {})
		var wears: String = garden.get("wears", "")
		return str([garden.get("avatar"), garden.get("colour"), wears, session.previews.has(wears), garden.get("joins"), _tag(tag)])
	return ""


## Avatars as you in a hand mirror, since picking one changes you; friends as a gate, since picking one takes you through.
func icon(item: Variant) -> Node3D:
	if not item is String:
		return null
	if item == "avatars":
		return _mirror()
	if item == "friends":
		return _gate()
	if item == "gardens":
		return _diorama("garden:%d" % session.world.shelf.current)
	if item == "new" or item.get_slice(":", 0) in ["backup", "garden", "start"]:
		return _diorama(item)
	return figure(item)


## Your gardens on a stone rim, backups of this one on an old wood one, new ones on fresh pale wood.
func _diorama(key: String) -> Node3D:
	var rim := Color(0.58, 0.56, 0.52) if key.begins_with("garden:") else Color(0.42, 0.3, 0.2) if key.begins_with("backup:") else Color(0.86, 0.74, 0.52)
	var began := Time.get_ticks_usec()
	var snap: Variant = _snapshot(key)
	var lay := Diorama.layout(snap.cmds if session.world.readable(snap) else [])
	var built := Diorama.build(lay, rim)
	Metrics.note("shelf: a diorama of %d parts" % lay.parts.size(), (Time.get_ticks_usec() - began) / 1000.0)
	return built


func _worn() -> String:
	for f: String in session.files:
		if session.worn_key != "" and session.files[f].get("key") == session.worn_key:
			return "file:" + f
	return "avatar:%d" % session.avatar


func _mirror() -> Node3D:
	const SIZE := 0.55
	var root := Node3D.new()
	var frame := Node3D.new()
	frame.scale = Vector3.ONE * SIZE
	ToolModels.mirror(frame)
	root.add_child(frame)
	var me := _person(_worn())
	me.scale *= 0.5
	me.position = (ToolModels.MIRROR_CENTRE - Vector3(0, ToolModels.MIRROR_GLASS.y * 0.4, -0.004)) * SIZE
	root.add_child(me)
	return root


func _gate() -> Node3D:
	const WIDTH := 0.036
	var root := Node3D.new()
	ToolModels.gate(root, WIDTH)
	var keys := _behind_gate()
	for i in keys.size():
		var who := _person("join:" + keys[i])
		who.scale *= 0.5
		who.position = Vector3((i - (keys.size() - 1) * 0.5) * 0.011, 0, -0.012 - 0.004 * (i % 2))
		root.add_child(who)
	return root


func _behind_gate() -> Array:
	var keys := session.nearby.keys()
	keys.sort()
	return keys.slice(0, 3)


func figure(key: String) -> Node3D:
	if key == "home":
		var home := Node3D.new()
		var cairn := _home()
		cairn.scale = Vector3.ONE * 0.25
		home.add_child(cairn)
		return home
	var root := Node3D.new()
	root.add_child(_person(key))
	if not _garden(key).joins:
		_ghost(root.get_child(0))
	var tag := key.trim_prefix("join:") if key.begins_with("join:") else "name" if key == "name" else ""
	if tag != "":
		var info := _tag(tag)
		_name_tag(root, info[0], info[1], info[2])
	return root


func _garden(key: String) -> Dictionary:
	var garden := {"avatar": session.avatar, "colour": session.colour, "wears": "", "joins": true}
	if key.begins_with("join:"):
		garden = session.nearby.get(key.trim_prefix("join:"), garden)
	elif key.begins_with("file:"):
		garden.wears = _file(key).get("key", "")
	elif key.begins_with("avatar:"):
		garden.avatar = key.trim_prefix("avatar:").to_int()
	return garden


func _file(key: String) -> Dictionary:
	return session.files.get(key.trim_prefix("file:"), {}) if key.begins_with("file:") else {}


func _person(key: String) -> Avatar:
	var garden := _garden(key)
	var wears: String = garden.wears
	var file := _file(key)
	var scene: Avatar.Worn = file.scene if file.get("scene") != null else session.look(wears, garden.avatar)
	var a := Avatar.open(scene, garden.colour, wears if session.previews.has(wears) else "")
	a.name = "Figure"
	a.stand()
	a.rotation.y = PI
	a.scale = Vector3.ONE * 0.032
	return a


## For someone near whom this build cannot join.
static func _ghost(figure: Node3D) -> void:
	if _ghost_mat == null:
		_ghost_mat = Meshes.glow(Color(0.25, 0.25, 0.28, 0.45))
	Meshes.ghostly(figure, _ghost_mat)


func _tag(k: String) -> Array:
	var me := session.me
	if k == "name":
		return [me.name, null, me.shared]
	if not session.nearby.has(k):
		return ["", null, true]
	var garden: Dictionary = session.nearby[k]
	var id := me.steam_id(garden.key)
	if id and _copied(garden.key):
		return ["", null, true]
	if id:
		return [me.steam_name(id), me.picture(id), true]
	return [garden.name, null, true]


## Anyone on the network can copy a friend's key, so one that two gardens announce names neither.
func _copied(key: int) -> bool:
	return session.nearby.values().filter(func(g: Dictionary) -> bool: return g.key == key).size() > 1


func _name_tag(root: Node3D, who: String, picture: Texture2D, shown: bool) -> void:
	if who.is_empty():
		return
	var tag := Node3D.new()
	tag.position.y = -0.008
	root.add_child(tag)
	var label := Label3D.new()
	label.text = who
	label.font_size = TAG_FONT
	label.pixel_size = TAG_PIXEL
	label.outline_size = 10
	label.outline_modulate = Color(0.12, 0.1, 0.08, 0.7)
	label.modulate = Color(1.0, 0.96, 0.86, 1.0 if shown else 0.45)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var width := ThemeDB.fallback_font.get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, TAG_FONT).x * TAG_PIXEL
	var left := -(width + (PICTURE + GAP if picture else 0.0)) * 0.5
	if picture:
		var sprite := Sprite3D.new()
		sprite.texture = picture
		sprite.pixel_size = PICTURE / picture.get_width()
		sprite.shaded = false
		sprite.position.x = left + PICTURE * 0.5
		tag.add_child(sprite)
		left += PICTURE + GAP
	label.position.x = left
	tag.add_child(label)


func _home() -> Node3D:
	var root := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.74, 0.7, 0.62)
	mat.roughness = 0.9
	var y := 0.0
	for i in 3:
		var s := Vector3(0.16, 0.08, 0.13) * (1.0 - i * 0.22)
		var mi := MeshInstance3D.new()
		mi.mesh = Meshes.rounded_box(0.4, 2, 31 + i)
		mi.material_override = mat
		mi.scale = s
		mi.position = Vector3(0, y + s.y * 0.5, 0)
		mi.rotation.y = i * 0.7
		root.add_child(mi)
		y += s.y * 0.9
	return root

