class_name Session
extends Node

## Design: docs/multiplayer.md.

const PORT := 7480
## A host takes the first free of PORTS ports; a beacon may name any of PORT_RANGE from PORT.
const PORTS := 8
const PORT_RANGE := 64
const BEACON_PORT := 7469
## Several, so instances on one machine each find the others.
const BEACON_PORTS := 4
const BEACON_EVERY := 1.0
const FORGET_AFTER := 4.0
## Caps on what the network can make us read a frame and remember.
const HEAR_PER_FRAME := 16
const MAX_NEARBY := 12
const MAX_PLAYERS := 8
const POSE_EVERY := 1.0 / 30.0
## Metres of the sender's scaled world.
const PALM_REACH := 2.0
const ROAM := AABB(Terrain.ROOM.position - Vector3.ONE * 40.0, Terrain.ROOM.size + Vector3.ONE * 80.0)
const FOLLOW := 18.0
const FOLDER_EVERY := 2.0
## A channel of its own, so building commands never wait behind an avatar file.
const FILE_CHANNEL := 1
## Avatar files handed out, and fetched for the picker, at once.
const SHELF_PEERS := 4
const FETCHES := 2
const STALL := 30.0
## Milliseconds. ENet's default drops a live peer when a large file's transfer meets a burst of Wi-Fi loss.
const SILENCE := 30000
## ENet's longest timeout in milliseconds: a link set to it never times out.
const PATIENT := 0x7fffffff
const CHUNK := 1 << 16
## Seconds until a failed or mismatched fetch retries; one that arrived unreadable never does while a beacon names it.
const RETRY := 30.0
## Metres a second.
const MAX_THROW := 20.0
const THROW_EVERY := 0.1
const COLOURS: Array[Color] = [Color(0.8, 0.45, 0.32), Color(0.45, 0.62, 0.42), Color(0.86, 0.66, 0.3), Color(0.38, 0.5, 0.72), Color(0.62, 0.4, 0.6), Color(0.3, 0.6, 0.6)]

var world: World
var rig: Rig
var feed: FeedTool:
	set(f):
		feed = f
		feed.threw.connect(func(from: Vector3, velocity: Vector3, seed: int) -> void:
			if not multiplayer.get_peers().is_empty():
				_threw.rpc(from, velocity, seed))
var avatar := 0
var colour := COLOURS[0]
var me: Persona
var port := 0
## 0 for an instance a test or script made without a port: it opens nothing, so runs side by side never meet.
var first_port := PORT
var beacon_port := BEACON_PORT
var lan := true
## {address, port}, or empty at home.
var visiting := {}
## By "address:port": {address, port, key, avatar, colour, wears, name, joins, seen}.
var nearby := {}
## By peer id.
var avatars := {}
var quality: Quality
var _files := true
var _grip_hands := [[], []]
## Two to a player. A leaving player's are hidden for the next to take up, never freed, so no animal is left holding
## a freed one.
var dishes: Array[Dish] = []
var _dishes := {}
var held := {}
var painting: EaselTool
var book: Book
var _sent_held: Array = []
## Of this player's avatar files; "" for none.
var folder := ""
## By file name: {seen, when, size, key, scene}. `seen` is modified time and size, so a file is read again only when it
## changes; `key` is "" until read, and `scene`, the wheel's figure, null unless it read as an avatar.
var files := {}
## The file to wear once it reads whole: the newest of the files that last changed, or the one chosen.
var _wanted := ""
var _reading := ""
## Only a file that read as an avatar; empty for a built-in avatar.
var worn := PackedByteArray()
## Named in the beacon so the picker can fetch the file before anyone joins; "" for a built-in avatar.
var worn_key := ""
## What this player wears as put on (`put_on`), which `Quality.own_way` chooses how to draw; its key "" for a built-in.
var _own: Avatar.Worn
## The way whose figures this player's body waits on (`_once_built`); null for none.
var _own_building: Avatar.Way
var _own_key := ""
## By file hash: this player's own and those nearby gardens' beacons name.
var previews := {}
## By peer: `_looks` [built-in avatar, colour], `_wearing` the hash of their file ("" for none).
var _looks := {}
var _wearing := {}
## By hash, while someone here wears one.
var _scenes := {}
## {task, peer, done}. Each callback reads its worker’s result after completion. `_waiting`: each player's latest.
var _jobs: Array[Dictionary] = []
## A read whose thread still waits for its share then ends unread.
var _leaving := false
var _waiting := {}
var _since_folder := INF
var _scanning := false
var _choice_during_scan := false
var _home := {}
var _key := 0
var _clock := 0.0
var _since_beacon := INF
var _since_pose := 0.0
var _beacon := PacketPeerUDP.new()
var _listen := PacketPeerUDP.new()
## Serves this player's file, length first, over TCP on the game's port. `_handing`: {peer, bytes, sent, opened}.
var _shelf := TCPServer.new()
var _shelved := PackedByteArray()
var _handing: Array[Dictionary] = []
## By hash: {peer, got, since, most}, then {} while one is read.
var _fetches := {}
## By hash: when a fetch last failed; INF for one that arrived and did not read.
var _failed := {}
var _targets := {}
## By peer.
var _thrown := {}
static var _protocol := 0


func _init(garden: World, player: Rig, look: int, from_port := PORT, on_lan := true, from_beacon := BEACON_PORT, who: Persona = null) -> void:
	name = "Session"
	# A system overlay pauses the garden, not the connection to its visitors.
	process_mode = Node.PROCESS_MODE_ALWAYS
	lan = on_lan
	beacon_port = BEACON_PORT if lan else clampi(from_beacon, 1024, 65536 - BEACON_PORTS)
	world = garden
	rig = player
	first_port = clampi(from_port, PORT, PORT + PORT_RANGE - PORTS) if from_port else 0
	var id := hash(OS.get_unique_id())
	avatar = posmod(look if look >= 0 else id, Avatar.BUILT_IN.size())
	colour = COLOURS[posmod(id / 7 + maxi(first_port - PORT, 0), COLOURS.size())]
	_key = randi()
	me = who if who else Persona.new("", 0, "", id)
	for i in Avatar.BUILT_IN.size():
		Avatar.built_in(i)


static func played(args: Dictionary, launched: bool) -> bool:
	return launched and not (args.has("script") or args.has("replay") or args.has("join") or args.has("port") or args.has("beacon-port"))


## A script's or a test's beacons stay on this machine, so players never see them.
func beacon_to() -> Array:
	return ["255.255.255.255", "127.0.0.1"] if lan else ["127.0.0.1"]


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer)
	multiplayer.peer_disconnected.connect(_on_gone)
	multiplayer.server_disconnected.connect(_dropped, CONNECT_DEFERRED)
	multiplayer.connection_failed.connect(_dropped, CONNECT_DEFERRED)
	multiplayer.connected_to_server.connect(func() -> void: world.hear("connected", [], world.me()))
	_beacon.set_broadcast_enabled(true)
	for p in (BEACON_PORTS if first_port else 0):
		if _listen.bind(beacon_port + p, "*" if lan else "127.0.0.1") == OK:
			break
	me.offer(_key)
	_own = Avatar.built_in(avatar)
	rig.wear(Avatar.open(_own, colour))
	host()


## With nobody joining it is single player, on the same code path.
func host() -> void:
	visiting = {}
	var peer := ENetMultiplayerPeer.new()
	for p in (range(first_port, first_port + PORTS) if first_port else []):
		var probe := PacketPeerUDP.new()
		if probe.bind(p) != OK:
			continue
		probe.close()
		if peer.create_server(p, MAX_PLAYERS - 1) == OK:
			port = p
			multiplayer.multiplayer_peer = peer
			_shelf.listen(p, "*" if lan else "127.0.0.1")
			print("session: hosting on port %d" % p)
			return
	port = 0
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()


## Ours waits in memory until we come back.
func join(address: String, at_port: int) -> bool:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(address, at_port) != OK:
		push_error("session: could not open a connection to %s:%d" % [address, at_port])
		return false
	if visiting.is_empty():
		world.settle()
		world.flush()
		_home = world.snapshot()
	_shelf.stop()
	_handing.clear()
	multiplayer.multiplayer_peer.close()
	_drop_avatars()
	multiplayer.multiplayer_peer = peer
	visiting = {"address": address, "port": at_port}
	world.hear("join", [address, at_port])
	return true


func _dropped() -> void:
	world.hear("dropped", [])
	go_home()


func go_home() -> void:
	if visiting.is_empty() and multiplayer.multiplayer_peer is ENetMultiplayerPeer:
		return
	print("session: home from ", visiting)
	world.hear("home", [])
	multiplayer.multiplayer_peer.close()
	_drop_avatars()
	# Laid once we host, what was still to come of the garden visited would be kept as ours.
	if not visiting.is_empty():
		world.drop_waiting()
	host()
	if not _home.is_empty():
		world.swap(_home)
	_home = {}


func _here() -> Vector3:
	return rig.head.global_position if rig != null else Vector3.ZERO


func players() -> int:
	return multiplayer.get_peers().size() + 1


func _on_peer(id: int) -> void:
	world.hear("peer_connected", [], id)
	# A script's or a test's peer is never dropped for going quiet: on a loaded machine one long frame starves its
	# link however alive it is, and its harness ends a run whose player stops. Leaving still says goodbye.
	var enet := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if enet != null and (multiplayer.is_server() or id == 1):
		var quiet := SILENCE if lan else PATIENT
		enet.get_peer(id).set_timeout(0, quiet, quiet)
	if multiplayer.is_server():
		world.welcome(id)
	_appear.rpc_id(id, avatar, colour)
	Cues.play(Cues.Act.PLAYER_JOINS, _here())
	if not worn.is_empty():
		_wear.rpc_id(id, worn, avatar)


func _on_gone(id: int) -> void:
	world.hear("peer_disconnected", [], id)
	print("session: player %d left" % id)
	Cues.play(Cues.Act.PLAYER_LEAVES, avatars[id].global_position if avatars.has(id) else _here())
	_forget(id)


func _drop_avatars() -> void:
	rig.body.holders.clear()
	rig.body.pose_requests.clear()
	_grip_hands = [[], []]
	for id in _looks.keys():
		_forget(id)


## Every per-player table is keyed by the ids `_appear` files in `_looks`.
func _forget(id: int) -> void:
	if avatars.has(id):
		avatars[id].let_go()
	avatars.erase(id)
	_targets.erase(id)
	_drop_dishes(id)
	_looks.erase(id)
	_wearing.erase(id)
	_waiting.erase(id)
	_thrown.erase(id)
	_prune()


func _process(delta: float) -> void:
	if delta > 2.0:
		print("session: a frame took %.1f s" % delta)
	rig.pose_body(delta)
	_grip_input()
	_clock += delta
	_since_beacon += delta
	if _since_beacon >= BEACON_EVERY:
		_since_beacon = 0.0
		_announce()
	_hear()
	_hand_out()
	_fetch()
	_since_folder += delta
	if _since_folder >= FOLDER_EVERY:
		_since_folder = 0.0
		_look_in_folder()
	_finish_jobs()
	Avatar.reap()
	if _own_building != null and _own_building.worn.ready(_own_building, 2):
		_redraw_own()
	if quality != null and quality.files() != _files:
		_files = quality.files()
		_redraw_own()
		for id: int in _wearing:
			if _wearing[id] != "":
				_dress(id, _scenes[_wearing[id]], _wearing[id], _way(id, _wearing[id]))
	var faces: Array[Vector3] = []
	for a: Avatar in avatars.values():
		if a.visible:
			faces.append(a.eyes.origin)
	rig.gaze.follow(rig.head.global_transform, faces, delta)
	_since_pose += delta
	if _since_pose >= POSE_EVERY and not multiplayer.get_peers().is_empty():
		_since_pose = 0.0
		var items := held_items()
		if _sent_held.is_empty() or range(items.size()).any(func(i: int) -> bool: return not HeldItem.same(items[i], _sent_held[i])):
			_held.rpc(items)
			_sent_held = items
		_pose.rpc(rig.head.global_transform, rig.left.body.global_transform, rig.right.body.global_transform, rig.gaze.look, rig.body.holders, rig.left.curls + rig.right.curls, rig.left.palm, rig.right.palm, rig.tracked_hands(), rig.speech.viseme, rig.speech.voice, get_viewport().use_xr, get_tree().paused, rig.body.pose_requests, rig.left.capsules, rig.right.capsules)
	var k := 1.0 - exp(-FOLLOW * delta)
	for id in _targets:
		var a: Avatar = avatars[id]
		var t: Array = _targets[id]
		a.pose(a.eyes.interpolate_with(t[0], k), a.hands[0].interpolate_with(t[1], k), a.hands[1].interpolate_with(t[2], k), Gaze.turned(a.look, t[3], k))
		var fingers := a.curls.duplicate()
		for f in fingers.size():
			fingers[f] = lerpf(fingers[f], t[4][f], k)
		a.curl(fingers, t[5])
		for s in 2:
			var dish: Dish = _dishes[id][s]
			dish.transform = a.hands[s]
			dish.eyes = a.eyes.origin
			var item: HeldItem = held[id][s]
			item.transform = a.hands[s]
			item.visible = a.visible
			if item.replaces_hand():
				a.fold(s)
			dish.visible = a.visible and item.feeds()
		for item: HeldItem in held[id].slice(2):
			item.transform = Torso.frame(a.eyes, a.torso)
			item.visible = a.visible


func _announce() -> void:
	if port == 0 or not visiting.is_empty():
		return
	var msg := beacon()
	for dest in beacon_to():
		for p in BEACON_PORTS:
			_beacon.set_dest_address(dest, beacon_port + p)
			_beacon.put_packet(msg)


## Nothing identifying, unless the player picked a name to show.
func beacon() -> PackedByteArray:
	var msg := {"cairnfold": protocol(), "key": _key, "port": port, "avatar": avatar, "colour": colour.to_html(false)}
	if me.shared and not me.steam():
		msg.name = me.name
	if worn_key != "" and _shelf.is_listening():
		msg.wears = worn_key
	return JSON.stringify(msg).to_utf8_buffer()


## Godot numbers a node's RPCs by name, so two builds whose networked methods differ call the wrong methods
## on each other and every edit a visitor makes is lost: a garden is joined only by builds with the same ones, and
## with the same ground, which a garden nobody sculpted does not send.
static func protocol() -> int:
	if _protocol == 0:
		_protocol = fingerprint([World, Session], World.FORMAT)
	return _protocol


static func fingerprint(scripts: Array[Script], format: int, lists := numbered()) -> int:
	var parts := PackedStringArray(["format %d" % format, "ground %s" % [[Terrain.HILLS, Terrain.SHORES, Terrain.SHORE_WIDTH, Terrain.SILL, Terrain.BEACH]]])
	for i in lists.size():
		parts.append("list %d %s" % [i, " ".join(lists[i])])
	for s in scripts:
		var rpcs: Dictionary = s.get_rpc_config()
		for m in s.get_script_method_list():
			if rpcs.has(m.name):
				parts.append("%s.%s(%s) %s" % [s.get_global_name(), m.name, ", ".join(m.args.map(func(a: Dictionary) -> String: return "%s: %s" % [a.name, type_string(a.type)])), rpcs[m.name]])
	parts.sort()
	return hash(parts)


static func numbered() -> Array[PackedStringArray]:
	var colours := PackedStringArray(COLOURS.map(func(c: Color) -> String: return c.to_html(false)))
	return [PackedStringArray(Hand.Tool.keys()), PackedStringArray(Cues.Act.keys()), PackedStringArray(Avatar.BUILT_IN), colours,
		PackedStringArray(HeldItem.Kind.keys()), PackedStringArray(Brushwork.Brush.keys()), PackedStringArray(Brushwork.Medium.keys()), PackedStringArray(Conure.PLUMAGES.keys())]


## Empty when the packet is not a beacon; `joins` is false for a build with other networked methods.
static func read_beacon(raw: PackedByteArray) -> Dictionary:
	var json := JSON.new()
	if json.parse(raw.slice(0, 512).get_string_from_utf8()) != OK:
		return {}
	var msg: Variant = json.data
	if not (msg is Dictionary and msg.get("cairnfold") is float and msg.get("key") is float and msg.get("port") is float and msg.get("avatar") is float):
		return {}
	var at := int(msg.port)
	if at < PORT or at >= PORT + PORT_RANGE:
		return {}
	var wears := str(msg.get("wears", ""))
	if not (wears.length() == 64 and wears.is_valid_hex_number()):
		wears = ""
	return {"key": int(msg.key), "port": at, "avatar": posmod(int(msg.avatar), Avatar.BUILT_IN.size()), "wears": wears, "colour": Color.from_string(str(msg.get("colour", "")), COLOURS[0]).clamp(), "name": Persona.clean(str(msg.get("name", ""))), "joins": msg.cairnfold == float(protocol())}


func _hear() -> void:
	for n in HEAR_PER_FRAME:
		if _listen.get_available_packet_count() <= 0:
			break
		var garden := read_beacon(_listen.get_packet())
		var ip := _listen.get_packet_ip()
		if garden.is_empty() or garden.key == _key:
			continue
		var where := "%s:%d" % [ip, garden.port]
		if not (nearby.has(where) or nearby.size() < MAX_NEARBY):
			continue
		garden.address = ip
		garden.seen = _clock
		nearby[where] = garden
	for key in nearby.keys():
		if _clock - nearby[key].seen > FORGET_AFTER:
			nearby.erase(key)
	_prune_previews()
	for garden in nearby.values():
		var wears: String = garden.wears
		if wears != "" and not previews.has(wears) and not _fetches.has(wears) and _fetches.size() < FETCHES and _clock - _failed.get(wears, -INF) > RETRY:
			var peer := StreamPeerTCP.new()
			if peer.connect_to_host(garden.address, garden.port) == OK:
				_fetches[wears] = {"peer": peer, "got": PackedByteArray(), "since": _clock, "most": Avatar.max_bytes()}
			else:
				_failed[wears] = _clock


func look(wears: String, built_in: int) -> Avatar.Worn:
	var scene: Avatar.Worn = previews.get(wears)
	return scene if scene else Avatar.built_in(built_in)


func previewing() -> bool:
	return not _fetches.is_empty()


## So a host changing avatars leaves nothing behind.
func _prune_previews() -> void:
	var named := {worn_key: true}
	for g in nearby.values():
		named[g.wears] = true
	for d: Dictionary in [previews, _failed]:
		for key in d.keys():
			if not named.has(key):
				d.erase(key)
	for key in _fetches.keys():
		if not named.has(key) and not _fetches[key].is_empty():
			_fetches[key].peer.disconnect_from_host()
			_fetches.erase(key)


## To anyone who connects: it is what any player who joins gets anyway.
func _hand_out() -> void:
	while _shelf.is_connection_available():
		var peer := _shelf.take_connection()
		if _handing.size() < SHELF_PEERS and worn_key != "":
			_handing.append({"peer": peer, "bytes": _shelved, "sent": 0, "opened": _clock})
		else:
			peer.disconnect_from_host()
	for i in range(_handing.size() - 1, -1, -1):
		var h := _handing[i]
		var peer: StreamPeerTCP = h.peer
		var bytes: PackedByteArray = h.bytes
		peer.poll()
		var status := peer.get_status()
		while status == StreamPeerTCP.STATUS_CONNECTED and h.sent < bytes.size():
			var put := peer.put_partial_data(bytes.slice(h.sent, h.sent + CHUNK))
			if put[0] != OK or put[1] == 0:
				break
			h.sent += put[1]
		if status == StreamPeerTCP.STATUS_ERROR or status == StreamPeerTCP.STATUS_NONE or _clock - h.opened > STALL:
			peer.disconnect_from_host()
			_handing.remove_at(i)


func _fetch() -> void:
	for key in _fetches.keys():
		var f: Dictionary = _fetches[key]
		if f.is_empty():
			continue
		var peer: StreamPeerTCP = f.peer
		peer.poll()
		var status := peer.get_status()
		# Taken out of the dictionary while it grows, so appending never copies what has already arrived.
		var got: PackedByteArray = f.got
		f.got = PackedByteArray()
		if status == StreamPeerTCP.STATUS_CONNECTED and peer.get_available_bytes() > 0:
			var part := peer.get_partial_data(peer.get_available_bytes())
			if part[0] == OK:
				got.append_array(part[1])
		f.got = got
		var want: int = got.decode_u32(0) + 4 if got.size() >= 4 else -1
		var whole := got.size() == want
		var failed: bool = status == StreamPeerTCP.STATUS_ERROR or (status == StreamPeerTCP.STATUS_NONE and not whole) or want > f.most + 4 or (want >= 0 and got.size() > want) or _clock - f.since > STALL
		if failed:
			_failed[key] = _clock
		if failed or whole:
			peer.disconnect_from_host()
			_fetches.erase(key)
		if whole and not failed:
			_fetches[key] = {}
			_read(got.slice(4), "", _previewed.bind(key))


func _previewed(key: String, _bytes: PackedByteArray, scene: Avatar.Worn, wanted: String) -> void:
	_fetches.erase(wanted)
	if not nearby.values().any(func(g: Dictionary) -> bool: return g.wears == wanted):
		return
	if key == wanted and scene:
		previews[wanted] = scene
	else:
		_failed[wanted] = INF if key == wanted else _clock
	print("session: a nearby garden's host wears %s%s" % [wanted, "" if previews.has(wanted) else ", which did not match or read"])


@rpc("any_peer", "reliable")
func _appear(look: int, tint: Color) -> void:
	world.hear("_appear", [look, tint])
	var id := multiplayer.get_remote_sender_id()
	if avatars.has(id):
		return
	_looks[id] = [posmod(look, Avatar.BUILT_IN.size()), tint.clamp()]
	_dress(id, Avatar.built_in(look), "", null)
	var taken: Array = _dishes.values().reduce(func(all: Array, pair: Array) -> Array: return all + pair, [])
	var pair: Array[Dish] = []
	for dish in dishes:
		if pair.size() < 2 and not taken.has(dish):
			pair.append(dish)
	while pair.size() < 2:
		var dish := Dish.new(false)
		add_child(dish)
		dishes.append(dish)
		pair.append(dish)
	_dishes[id] = pair
	var models: Array[HeldItem] = []
	for side in 4:
		var item := HeldItem.new()
		item.add_to_group(HeldItem.GROUP)
		item.easels = painting.easels if painting != null else null
		item.terrain = world.terrain
		add_child(item)
		models.append(item)
	held[id] = models
	_sent_held.clear()


func _drop_dishes(id: int) -> void:
	for item: HeldItem in held.get(id, []):
		item.queue_free()
	held.erase(id)
	for dish: Dish in _dishes.get(id, []):
		dish.visible = false
	_dishes.erase(id)


## Empty for a built-in avatar, which they keep until the file has read and passes the limits.
@rpc("any_peer", "reliable", "call_remote", FILE_CHANNEL)
func _wear(bytes: PackedByteArray, look: int) -> void:
	world.hear("_wear", [bytes, look])
	var id := multiplayer.get_remote_sender_id()
	print("session: player %d sent %d bytes of avatar%s" % [id, bytes.size(), "" if _looks.has(id) else " before appearing"])
	if not _looks.has(id):
		return
	_looks[id][0] = posmod(look, Avatar.BUILT_IN.size())
	_waiting[id] = bytes
	_read_waiting()


## One read per player at a time, of the latest each sent, so nobody can queue up reads.
func _read_waiting() -> void:
	for id in _waiting.keys():
		if _jobs.any(func(j: Dictionary) -> bool: return j.peer == id):
			continue
		var bytes: PackedByteArray = _waiting[id]
		_waiting.erase(id)
		if bytes.is_empty():
			_wearing[id] = ""
			_dress(id, Avatar.built_in(_looks[id][0]), "", null)
			_prune()
		else:
			_read(bytes, "", _worn_by_peer.bind(id), id, Avatar.texture_budget(), 0, false, true)


func _worn_by_peer(key: String, _bytes: PackedByteArray, scene: Avatar.Worn, id: int) -> void:
	if not _looks.has(id):
		return
	if scene == null:
		print("session: player %d's file stands as a built-in" % id)
		return
	print("session: player %d wears %s" % [id, key])
	_wearing[id] = key
	_scenes.get_or_add(key, scene)
	_dress(id, _scenes[key], key, _way(id, key))
	_prune()


## Players drawn the way `key` stand in built-in bodies, its price past the headroom (People.refused), until a cheaper
## way is priced. This player's own body is drawn the next way of its file.
func refuse(key: String, tried := false) -> void:
	if quality.refuses(rig.body, key, tried):
		_redraw_own()
	for id: int in avatars.keys():
		var a: Avatar = avatars[id]
		if quality.refuses(a, key, tried) and _scenes.has(a.source):
			_dress(id, _scenes[a.source], a.source, null)


## Players, this one first, are drawn a dearer way of their files where the headroom now lets one in (People.reopened).
func reoffer() -> void:
	_redraw_own()
	for id: int in avatars.keys():
		var a: Avatar = avatars[id]
		if _scenes.has(a.source):
			var way := quality.dearer(a, _scenes[a.source])
			if way != null:
				_dress(id, _scenes[a.source], a.source, way)


func _way(id: int, key: String) -> Avatar.Way:
	return quality.way(key, _scenes[key], avatars.get(id)) if quality != null else Avatar.ways(_scenes[key], key)[0]


func _dress(id: int, scene: Avatar.Worn, key: String, way: Avatar.Way) -> void:
	var a := Avatar.drawn(scene, _looks[id][1], key, way, _looks[id][0])
	a.add_to_group(Avatar.DRAWN)
	a.evaluator.set_builtin("IsLocal", 0.0)
	a.ground = func(p: Vector3) -> float: return rig.floor_under.call(p)
	var old: Avatar = avatars.get(id)
	a.visible = old != null and old.visible
	if old != null:
		a.posture.take(old.posture)
		a.palms = old.palms
		for side in 2:
			a.track_hand(side, old.capsules[side])
		a.pose(old.eyes, old.hands[0], old.hands[1], old.look)
		old.let_go()
	add_child(a)
	avatars[id] = a
	if quality != null:
		quality.watch(a)


func _prune() -> void:
	for key in _scenes.keys():
		if not _wearing.values().has(key):
			_scenes.erase(key)


static func sha256(bytes: PackedByteArray) -> String:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_SHA256)
	if not bytes.is_empty():
		h.update(bytes)
	return h.finish().hex_encode()


## Putting the newest file on closes the wheel (`Rig.wear`).
func dressing() -> bool:
	return _since_folder == INF or _scanning or _wanted != ""


func choose_avatar(look: int) -> void:
	_choice_during_scan = _scanning
	_wanted = ""
	avatar = posmod(look, Avatar.BUILT_IN.size())
	_set_look("", PackedByteArray(), null)


## The wheel's figure of a file is read small (`Avatar.FIGURE_TEXTURE_BYTES`), so the file is read again, whole, to
## wear it.
func wear_file(f: String) -> void:
	var file: Dictionary = files.get(f, {})
	if file.get("scene") != null:
		_choice_during_scan = _scanning
		_wanted = f if file.key != worn_key else ""
		_read_next()


func _look_in_folder() -> void:
	if folder == "" or _scanning:
		return
	_scanning = true
	_choice_during_scan = false
	var directory := folder
	var found := {}
	var task := Thread.new()
	task.start(func() -> void:
		Avatar.trace_import("list")
		for f in DirAccess.get_files_at(directory):
			if f.get_extension().to_lower() in Avatar.FILES and not Avatar.is_fallback(f):
				var path := directory.path_join(f)
				var back := Avatar.fallback_of(path)
				Avatar.trace_import("stat")
				var when := FileAccess.get_modified_time(path)
				var size := FileAccess.get_size(path)
				if back != "":
					when = maxi(when, FileAccess.get_modified_time(back))
					size += FileAccess.get_size(back)
				found[f] = [when, size])
	_jobs.append({"task": task, "peer": 0, "done": _scanned.bind(directory, found)})


func _scanned(directory: String, found: Dictionary) -> void:
	_scanning = false
	if directory != folder:
		return
	var gone := []
	for f in files.keys():
		if not found.has(f):
			gone.append(files[f].key)
			files.erase(f)
	if worn_key != "" and gone.has(worn_key):
		_set_look("", PackedByteArray(), null)
	if not files.has(_wanted):
		_wanted = ""
	var newest := ""
	for f in found:
		var when: int = found[f][0]
		var seen := "%d %d" % found[f]
		if files.get(f, {}).get("seen") != seen:
			files[f] = {"seen": seen, "when": when, "size": found[f][1], "key": "", "scene": null}
			if newest == "" or when > files[newest].when:
				newest = f
	if newest != "" and not _choice_during_scan:
		_wanted = newest
	_read_next()


## One read at a time, so a read's memory is never reserved against another's: the file wanted, whole, then the
## heaviest figure unread, since a read needs memory by its file's size and every figure read holds some.
func _read_next() -> void:
	if _reading != "":
		return
	var whole := _wanted != ""
	if whole:
		_reading = _wanted
	else:
		for f in files:
			if files[f].key == "" and (_reading == "" or files[f].size > files[_reading].size):
				_reading = f
	if _reading != "":
		var budget := Avatar.texture_budget() if whole else Avatar.FIGURE_TEXTURE_BYTES
		var file := files[_reading] as Dictionary
		var figure_size: int = file.size if whole and file.scene != null else 0
		_read(PackedByteArray(), folder.path_join(_reading), _have_file.bind(_reading, file.seen, whole), 0, budget, figure_size, whole, whole)


func _have_file(key: String, bytes: PackedByteArray, scene: Avatar.Worn, f: String, seen: String, whole: bool) -> void:
	_reading = ""
	if files.get(f, {}).get("seen") == seen:
		if not whole:
			if scene == null:
				print("session: %s stands as a built-in" % folder.path_join(f))
			files[f].merge({"key": key, "scene": scene}, true)
		elif f == _wanted:
			_wanted = ""
			if (scene == null or scene.part == Avatar.FALLBACK) and files[f].scene != null:
				if key == files[f].key:
					print("session: %s was not read whole, so its figure is worn" % folder.path_join(f))
					files[f].scene.fallback = scene
					scene = files[f].scene
			if scene != null and key != worn_key:
				_set_look(key, bytes, scene)
	_read_next()


func _set_look(key: String, bytes: PackedByteArray, scene: Avatar.Worn) -> void:
	worn = bytes
	if not world.replayed:
		put_on.call_deferred(scene, key, bytes, avatar, colour)
	previews.erase(worn_key)
	worn_key = key
	_shelved = PackedByteArray([0, 0, 0, 0]) + worn
	_shelved.encode_u32(0, worn.size())
	if key != "":
		previews[key] = scene
	print("session: wearing %s" % (key if key != "" else "a built-in avatar"))
	if not multiplayer.get_peers().is_empty():
		_wear.rpc(worn, avatar)


## The record keeps it as `look` (its file as a hash, PlayLog). A choice is put on between frames, where a replay
## puts the record's on, so the rig refits the player (`Rig.fit`) from the same frame in both.
func put_on(scene: Avatar.Worn, key: String, bytes: PackedByteArray, look: int, tint: Color) -> void:
	world.hear("look", [bytes, look, tint])
	avatar = look
	colour = tint
	_own = scene if scene != null else Avatar.built_in(look)
	_own_key = key if scene != null else ""
	var way: Avatar.Way = null
	if quality != null:
		way = _once_built(quality.own_way(_own, _own_key, rig.body))
	elif _own_key != "":
		way = Avatar.ways(_own, _own_key, true)[0]
	rig.wear(Avatar.drawn(_own, colour, _own_key, way, avatar), _own.eye.y)
	if quality != null:
		quality.own = rig.body


## `way` once the body's figure and the teleport preview's are built. Null until then, a built-in body standing in, but for a
## body already priced, which stays.
func _once_built(way: Avatar.Way) -> Avatar.Way:
	_own_building = way if way != null and not quality.built(way, 2) else null
	if _own_building != null:
		quality.people.hold_back(way.key)
	return way if _own_building == null else null


func _redraw_own() -> void:
	var now := rig.body.way.key if rig.body.way != null else ""
	var way := quality.own_way(_own, _own_key, rig.body)
	_own_building = null
	if way != null and way.key != now:
		way = _once_built(way)
		if way == null and quality.people.cost(now) != Vector2.ZERO:
			return
	if _own_key != "" and (way.key if way != null else "") != now:
		print("session: this player's avatar drawn %s" % Avatar.said(way))
		quality.people.redrawn(now)
		rig.redraw(Avatar.drawn(_own, colour, _own_key, way, avatar))
		quality.own = rig.body


## On a thread of its own: glibc keeps what a thread freed for that thread, so the pool's sixteen would each come to hold
## an avatar's gigabyte. `done(hash, bytes, scene)` follows on this one, `scene` null unless it read as an avatar.
## `peer` is whose file it is, 0 for this player's own or a picker fetch; `fallback` reads the creator's fallback a file
## carries, as for a figure drawn for someone else.
func _read(bytes: PackedByteArray, path: String, done: Callable, peer := 0, budget := Avatar.texture_budget(), figure_size := 0, player := false, fallback := false) -> void:
	var out := {}
	var task := Thread.new()
	task.start(func() -> void:
		if _leaving:
			return
		var b := Avatar.file_bytes(path) if path != "" else bytes
		# What the allocator keeps of the last read counts as taken, so it is given back where this one might want it.
		if Avatar.available_memory() < b.size() * 20:
			AvatarModel.release_freed()
		var scene := Avatar.read(b, Avatar.available_memory(), budget, fallback) if not b.is_empty() else null
		if player and scene != null:
			scene.prepare_player()
		# A refused full read may still wear the cached figure. Verify its bytes on this worker, ungated: its figure read them.
		if b.is_empty() and figure_size > 0:
			Avatar.trace_import("read figure")
			b = Avatar.file_bytes(path, 1 << 62)
			if len(b) != figure_size:
				b = PackedByteArray()
		out.merge({"key": sha256(b), "bytes": b, "scene": scene})
		# It holds each allocator lock for as long as it works, 60 ms that a frame may wait.
		if Avatar.available_memory() < Avatar.launch_memory / 2:
			AvatarModel.release_freed()
	, Thread.PRIORITY_LOW)
	_jobs.append({"task": task, "peer": peer, "done": func() -> void: done.call(out.key, out.bytes, out.scene)})


func _exit_tree() -> void:
	_leaving = true
	_shelf.stop()
	for job in _jobs:
		job.task.wait_to_finish()
	_jobs.clear()


func _finish_jobs() -> void:
	for i in range(_jobs.size() - 1, -1, -1):
		var job := _jobs[i]
		if not job.task.is_alive():
			job.task.wait_to_finish()
			_jobs.remove_at(i)
			job.done.call()
			_read_waiting()


@rpc("any_peer", "reliable")
func _threw(from: Vector3, velocity: Vector3, seed: int) -> void:
	world.hear("_threw", [from, velocity, seed])
	var id := multiplayer.get_remote_sender_id()
	if feed == null or not avatars.has(id) or _clock - _thrown.get(id, -INF) < THROW_EVERY:
		return
	if not (from.is_finite() and ROAM.has_point(from) and velocity.is_finite() and velocity.length() < MAX_THROW):
		return
	_thrown[id] = _clock
	feed.toss(from, velocity, seed)


## Left hand, right hand, then each shoulder.
func held_items() -> Array:
	return [HeldItem.describe(rig.left, painting, book), HeldItem.describe(rig.right, painting, book), HeldItem.perched(rig, 0), HeldItem.perched(rig, 1)]


## `look` is in the head's frame; each palm is relative to its hand.
@rpc("any_peer", "unreliable_ordered")
func _pose(eyes: Transform3D, left: Transform3D, right: Transform3D, look: Vector3, holders := {}, fingers := PackedFloat32Array(), left_palm := Transform3D(), right_palm := Transform3D(), tracked := 3, viseme := 0, voice := 0.0, vr := false, away := false, pose_requests := PackedInt32Array(), left_shape := PackedVector4Array(), right_shape := PackedVector4Array()) -> void:
	world.hear("_pose", [eyes, left, right, look, holders, fingers, left_palm, right_palm, tracked, viseme, voice, vr, away, pose_requests, left_shape, right_shape])
	if tracked < 0 or tracked > 3 or viseme < 0 or viseme > 14 or not (voice >= 0.0 and voice <= 1.0):
		return
	var id := multiplayer.get_remote_sender_id()
	for t in [eyes, left, right]:
		if not (t.is_finite() and absf(t.basis.determinant()) > 1e-3 and ROAM.has_point(t.origin)):
			return
	for t in [left_palm, right_palm]:
		if not (t.is_finite() and absf(t.basis.determinant()) > 1e-3 and t.origin.length() < PALM_REACH):
			return
	if not HandShape.valid_capsules(left_shape, left.origin) or not HandShape.valid_capsules(right_shape, right.origin):
		return
	if not (avatars.has(id) and look.is_finite() and look.length() > 0.1):
		return
	var avatar: Avatar = avatars[id]
	if avatar.stand_in:
		holders = {}
		pose_requests = PackedInt32Array()
	if pose_requests.size() > avatar.physbone_count():
		return
	for physbone in holders:
		var holder: Variant = holders[physbone]
		if not physbone is int or not (0 <= physbone and physbone < avatar.physbone_count()):
			return
		if not holder is Array or holder.size() not in [3, 5] or not holder[0] is int or not holder[1] is int or holder[1] < 0 or holder[1] > 1:
			return
		if holder.size() == 5 and (not holder[3] is int or holder[3] < 0 or holder[3] > 2 * HandShape.TIPS.size() or holder[3] % 2 != 0 or not holder[4] is float or not (holder[4] >= 0.0 and holder[4] <= 1.0)):
			return
		if not holder[2] is int or holder[2] < 0 or holder[2] >= avatar.worn.packed.bones.size():
			return
		if avatar.evaluator.physbone_bones(physbone).find(holder[2]) <= 0:
			return
	for index in pose_requests:
		if index < 0 or index >= avatar.physbone_count() or holders.has(index):
			return
	avatar.track_hand(0, left_shape)
	avatar.track_hand(1, right_shape)
	avatar.pose_requests = pose_requests
	avatar.holders = holders
	if fingers.size() != 10 or not Array(fingers).all(func(c: float) -> bool: return c >= 0.0 and c <= 1.0):
		fingers = PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
		tracked = 0
	avatar.speak(viseme, voice)
	avatar.tracking(tracked, vr, away)
	var target := [eyes.orthonormalized(), left.orthonormalized(), right.orthonormalized(), look.normalized(), fingers, tracked]
	avatar.palms = [left_palm.orthonormalized(), right_palm.orthonormalized()]
	if not avatar.visible:
		avatar.visible = true
		avatar.pose(target[0], target[1], target[2], target[3])
	_targets[id] = target


@rpc("any_peer", "reliable")
func _held(items: Array) -> void:
	world.hear("_held", [items])
	var id := multiplayer.get_remote_sender_id()
	if not held.has(id) or items.size() != 4:
		return
	for item in items:
		if item is not Array or not HeldItem.valid(item):
			return
	for side in 4:
		(held[id][side] as HeldItem).show_state(items[side])


## Grips first, chosen by the owner of the PhysBone gripped (`_hold_physbone`); then every avatar's PhysBones follow the
## hands holding them and feel the hands of every other avatar, and its plugs bend into their sockets.
func _grip_input() -> void:
	var mine := multiplayer.get_unique_id()
	var active := not get_tree().paused
	var choices := avatars.duplicate()
	choices[mine] = rig.body
	for side in rig.hands.size():
		var hand := rig.hands[side]
		rig.body.track_hand(side, hand.capsules)
		var buttons := hand.buttons
		var selected: Array = _grip_hands[side]
		if not selected.is_empty() and (not active or not buttons.held("grab") or not hand.tracked() or hand.picking or hand.tool != Hand.Tool.NONE):
			_grip_request(selected[0], side, -1, active and hand.tracked() and buttons.released("grab") and buttons.held("tool"))
			_grip_hands[side] = []
			selected = []
		if active and selected.is_empty() and buttons.pressed("grab") and hand.tracked() and not hand.picking and hand.tool == Hand.Tool.NONE and not hand.taken():
			var shape := HandShape.grip_shape(hand.global_position, hand.capsules)
			var nearest := INF
			for id: int in choices:
				var avatar: Avatar = choices[id]
				if avatar.stand_in or not avatar.is_visible_in_tree():
					continue
				for physbone in avatar.physbone_count():
					if avatar.holders.has(physbone) or not avatar.grabbable(physbone, id != mine):
						continue
					var hit := avatar.nearest_bone(physbone, shape, 0.12)
					if not hit.is_empty() and hit[0] < nearest:
						nearest = hit[0]
						selected = [id, physbone]
			if not selected.is_empty():
				_grip_hands[side] = selected
				_grip_request(selected[0], side, selected[1])
		if not selected.is_empty():
			hand.hold()
	for physbone: int in rig.body.holders.keys():
		var holder: Array = rig.body.holders[physbone]
		if _grip_hand(holder[0], holder[1], holder) == null:
			rig.body.holders.erase(physbone)
	Avatar.exchange(choices)
	for id: int in choices:
		var a: Avatar = choices[id]
		var at := {}
		for physbone: int in a.holders:
			var holder: Array = a.holders[physbone]
			var hand: Variant = _grip_hand(holder[0], holder[1], holder)
			if hand != null:
				at[physbone] = hand
		a.grips(at)


func _grip_hand(peer: int, side: int, holder := []) -> Variant:
	var avatar: Avatar = rig.body if peer == multiplayer.get_unique_id() else avatars.get(peer)
	if avatar == null or (peer == multiplayer.get_unique_id() and not rig.hands[side].tracked()):
		return null
	var shape := avatar.capsules[side]
	if holder.size() == 5:
		if shape.is_empty():
			return null
		return HandShape.point(shape, holder[3]).lerp(HandShape.point(shape, holder[3] + 1), holder[4])
	if peer == multiplayer.get_unique_id():
		return rig.hands[side].global_position
	return avatar.hands[side].origin


func _grip_request(owner: int, side: int, physbone: int, pose := false) -> void:
	if owner == multiplayer.get_unique_id():
		_hold_physbone(owner, side, physbone, pose)
	elif owner in multiplayer.get_peers():
		# The reliable press can precede the pose that first puts a finger in contact.
		var hand := rig.hands[side]
		_grab_physbone.rpc_id(owner, side, physbone, pose, hand.global_position, hand.capsules)


@rpc("any_peer", "reliable")
func _grab_physbone(side: int, physbone: int, pose: bool, palm: Vector3, shape: PackedVector4Array) -> void:
	world.hear("_grab_physbone", [side, physbone, pose, palm, shape])
	var peer := multiplayer.get_remote_sender_id()
	if physbone >= 0:
		if not avatars.has(peer) or side < 0 or side > 1 or not ROAM.has_point(palm) or not palm.is_finite() or not HandShape.valid_capsules(shape, palm):
			return
		(avatars[peer] as Avatar).track_hand(side, shape)
	_hold_physbone(peer, side, physbone, pose)


func _hold_physbone(peer: int, side: int, physbone: int, pose := false) -> void:
	if side < 0 or side > 1:
		return
	for held in rig.body.holders.keys():
		if rig.body.holders[held].slice(0, 2) == [peer, side]:
			rig.body.holders.erase(held)
			if physbone == -1 and pose:
				rig.body.pose_requests.append(held)
	if rig.body.stand_in or physbone < 0 or physbone >= rig.body.physbone_count() or rig.body.holders.has(physbone) or not rig.body.grabbable(physbone, peer != multiplayer.get_unique_id()):
		return
	var hand: Variant = _grip_hand(peer, side)
	if hand == null:
		return
	var avatar: Avatar = rig.body if peer == multiplayer.get_unique_id() else avatars[peer]
	var hit := rig.body.nearest_bone(physbone, HandShape.grip_shape(hand, avatar.capsules[side]), 0.2)
	if not hit.is_empty():
		var request := rig.body.pose_requests.find(physbone)
		if request >= 0:
			rig.body.pose_requests.remove_at(request)
		rig.body.holders[physbone] = [peer, side] + hit.slice(1)
