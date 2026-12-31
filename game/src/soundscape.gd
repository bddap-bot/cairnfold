class_name Soundscape
extends Node

## Music and meadow beds pre-rendered by scripts/compose.py; this node plays the piece of the season on show, sets
## layer volumes and places the birds. Action sounds are Cues'.

## A section's stems are the first of these: winter's sections alone carry `bells`, its festive layer.
const STEMS := ["bed", "lead", "orn", "bells"]
## dB per STEMS layer; building keeps the bed and lets the tune and the bells recede.
const IDLE := [0.0, 0.0, 0.0, 0.0]
const BUILDING := [-3.0, -14.0, -40.0, -40.0]
const MUSIC_DB := -5.0
## Seconds for one season's piece to fade out and the next one's to fade in.
const SEASON_FADE := 3.0
## Its own bus, so its loudness reads apart from the meadow's.
const MUSIC_BUS := "Music"
const QUIET_AFTER := 4.0
## Sun elevation in degrees.
const DAWN := Vector2(-10.0, 2.0)
## Head height over the ground in metres.
const ALOFT := Vector2(6.0, 25.0)
const SONGS := 8
const HOOTS := 3
## Mean seconds between calls at full level.
const SONG_EVERY := 5.0
const HOOT_EVERY := 25.0
## Metres: AWAY from the head across the ground, PERCH over the ground.
const AWAY := Vector2(10.0, 30.0)
const PERCH := Vector2(2.0, 7.0)
const BIRD_DB := -24.0
const NIGHT_DB := -28.0
## The lake laps at whichever of Terrain.SHORES is nearer, SHORE_OFF metres down its bank and beside the head for up to
## SHORE_ALONG metres either way.
const LAP_DB := -13.0
const LAP_UNIT := 9.0
const LAP_REACH := 75.0
const SHORE_OFF := 4.0
const SHORE_ALONG := 24.0
## Leaves rustle in the crown nearest the head, bare trees' not at all.
const LEAVES_DB := -9.0
const LEAVES_UNIT := 4.0
const LEAVES_REACH := 30.0
## Metres a second the rustle moves from one crown to the next at, so it never jumps.
const LEAVES_DRIFT := 6.0
## Seconds between looks for the nearest among the garden's hundreds.
const CROWN_EVERY := 0.25
## Per second, so surfacing from a pond brings the crickets back gently.
const NIGHT_EASE := 1.0

var tool: WallTool
var rig: Rig
var terrain: Terrain
var look: Look
var night := AudioStreamPlayer.new()
var rng := RandomNumberGenerator.new()
var _songs: Array[AudioStream] = []
var _hoots: Array[AudioStream] = []
var bird := AudioStreamPlayer3D.new()
var lap := AudioStreamPlayer3D.new()
var leaves := AudioStreamPlayer3D.new()
## Flora.crowned's: middle, over its ground, and radius.
var _crowns := PackedVector4Array()
var _crown := Vector3.ZERO
var _crown_due := 0.0
var _dark := 0.0
## One looping playlist of its sections per Palette.SEASONS entry; only the shown season's is heard.
var pieces: Array[AudioStreamPlayer] = []
var levels := PackedFloat32Array()
var meadow := AudioStreamPlayer.new()
var sections: Array[AudioStreamSynchronized] = []
var gains := IDLE.duplicate()
var since_edit := INF
## Per piece, the second each of its sections starts at.
var _starts: Array[PackedFloat32Array] = []
var _shown := -1


func _init(builder: WallTool, flora_tool: FloraTool, player: Rig, land: Terrain, light: Look, seed: int) -> void:
	tool = builder
	terrain = land
	rig = player
	look = light
	rng.seed = seed
	tool.built.connect(_on_edit)
	flora_tool.planted.connect(_on_edit)
	flora_tool.flora.crowned.connect(func(crowns: PackedVector4Array) -> void: _crowns = crowns)
	bus(MUSIC_BUS)
	var manifest: Array = preload("res://audio/music.json").data
	for season: Dictionary in Palette.SEASONS:
		var list := AudioStreamPlaylist.new()
		list.loop = true
		list.fade_time = 3.0
		var starts := PackedFloat32Array()
		var at := 0.0
		for s: Dictionary in manifest:
			if s.season != season.name:
				continue
			var sync := AudioStreamSynchronized.new()
			sync.stream_count = s.stems.size()
			for j in s.stems.size():
				var ogg: AudioStreamOggVorbis = load("res://audio/music/%s.%s.ogg" % [s.name, s.stems[j]])
				ogg.bpm = s.bpm
				ogg.beat_count = int(s.beats)
				sync.set_sync_stream(j, ogg)
			list.stream_count = starts.size() + 1
			list.set_list_stream(starts.size(), sync)
			sections.append(sync)
			starts.append(at)
			at += s.beats * 60.0 / s.bpm
		var piece := AudioStreamPlayer.new()
		piece.stream = list
		piece.bus = MUSIC_BUS
		piece.volume_db = -80.0
		add_child(piece)
		pieces.append(piece)
		levels.append(0.0)
		_starts.append(starts)
	var bed: AudioStreamOggVorbis = preload("res://audio/meadow.ogg")
	bed.loop = true
	meadow.stream = bed
	meadow.volume_db = -6.0
	add_child(meadow)
	var crickets: AudioStreamOggVorbis = preload("res://audio/night.ogg")
	crickets.loop = true
	night.stream = crickets
	night.volume_db = -80.0
	add_child(night)
	var lapping: AudioStreamOggVorbis = preload("res://audio/lap.ogg")
	lapping.loop = true
	lap.stream = lapping
	lap.volume_db = LAP_DB
	lap.unit_size = LAP_UNIT
	lap.max_distance = LAP_REACH
	add_child(lap)
	var rustling: AudioStreamOggVorbis = preload("res://audio/leaves.ogg")
	rustling.loop = true
	leaves.stream = rustling
	leaves.volume_db = LEAVES_DB
	leaves.unit_size = LEAVES_UNIT
	leaves.max_distance = LEAVES_REACH
	add_child(leaves)
	for i in SONGS:
		_songs.append(Main.need("res://audio/birds/song%d.ogg" % i))
	for i in HOOTS:
		_hoots.append(Main.need("res://audio/birds/hoot%d.ogg" % i))
	bird.unit_size = Calls.UNIT
	bird.max_db = 0.0
	bird.max_distance = 60.0
	add_child(bird)


func _ready() -> void:
	var start := randi()
	for i in pieces.size():
		pieces[i].play(_starts[i][start % _starts[i].size()])
		pieces[i].stream_paused = true
	meadow.play(randf() * meadow.stream.get_length())
	night.play(randf() * night.stream.get_length())
	lap.play()
	leaves.play()


## Restarts the shown season's piece from its first section.
func restart() -> void:
	pieces[Palette.shown].play()


func _process(delta: float) -> void:
	since_edit += delta
	var building := tool.busy() or since_edit < QUIET_AFTER
	var target: Array = BUILDING if building else IDLE
	for j in STEMS.size():
		var g := eased(gains[j], target[j], delta)
		if absf(g - gains[j]) > 0.01:
			gains[j] = g
			for s in sections:
				if j < s.stream_count:
					s.set_sync_stream_volume(j, g)
	if Palette.shown != _shown:
		# The first frame comes after the garden has loaded and set its season, which starts at full.
		if _shown == -1:
			levels[Palette.shown] = 1.0
		_shown = Palette.shown
		print("music: %s's piece" % Palette.SEASONS[_shown].name)
	levels = faded(levels, Palette.shown, delta)
	for i in pieces.size():
		pieces[i].volume_db = MUSIC_DB + linear_to_db(maxf(levels[i], 0.001))
		pieces[i].stream_paused = levels[i] < 0.001
	_meadow(delta)


func _meadow(delta: float) -> void:
	var head := rig.head.global_position
	lap.position = shore_near(head)
	leaves.stream_paused = rig.under or _crowns.is_empty()
	if not leaves.stream_paused:
		_crown_due -= delta
		if _crown_due <= 0.0:
			_crown_due = CROWN_EVERY
			_crown = crown_near(head, _crowns)
			_crown.y += terrain.height_at(_crown.x, _crown.z)
		leaves.position = leaves.position.move_toward(_crown, LEAVES_DRIFT * delta) if leaves.position.distance_to(_crown) < LEAVES_REACH else _crown
	var elevation := Daylight.elevation(look.time)
	var above := head.y - terrain.height_at(head.x, head.z)
	var dark := night_level(elevation, above, rig.under)
	_dark = move_toward(_dark, dark, NIGHT_EASE * delta)
	night.volume_db = NIGHT_DB + linear_to_db(maxf(_dark, 0.001))
	night.stream_paused = _dark < 0.001
	if bird.playing:
		return
	var day := song_level(elevation, above, rig.under)
	if rng.randf() < delta * day / SONG_EVERY:
		_call(_songs, head, day)
	elif rng.randf() < delta * dark / HOOT_EVERY:
		_call(_hoots, head, dark)


## Each piece's level, 0 to 1, a frame on: the shown season's toward 1, the others toward 0.
static func faded(from: PackedFloat32Array, shown: int, delta: float) -> PackedFloat32Array:
	var out := from.duplicate()
	for i in out.size():
		out[i] = move_toward(out[i], 1.0 if i == shown else 0.0, delta / SEASON_FADE)
	return out


## The bus named so, added sending to the master bus if there is none yet.
static func bus(name: String) -> int:
	var at := AudioServer.get_bus_index(name)
	if at == -1:
		AudioServer.add_bus()
		at = AudioServer.bus_count - 1
		AudioServer.set_bus_name(at, name)
	return at


## The music's peak this mix in dB, -200 silent; NAN without a Music bus.
static func music_db() -> float:
	var at := AudioServer.get_bus_index(MUSIC_BUS)
	if at == -1:
		return NAN
	return maxf(AudioServer.get_bus_peak_volume_left_db(at, 0), AudioServer.get_bus_peak_volume_right_db(at, 0))


static func eased(gain: float, target: float, delta: float) -> float:
	var rate := 1.5 if target < gain else 0.25
	return lerpf(gain, target, 1.0 - exp(-rate * delta))


static func effect_index(bus: int, effect: AudioEffect) -> int:
	for i in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus, i) == effect:
			return i
	return -1


static func song_level(elevation: float, above: float, under: bool) -> float:
	return 0.0 if under else smoothstep(DAWN.x, DAWN.y, elevation) * _low(above)


static func night_level(elevation: float, above: float, under: bool) -> float:
	return 0.0 if under else Daylight.night(elevation) * _low(above)


static func _low(above: float) -> float:
	return 1.0 - smoothstep(ALOFT.x, ALOFT.y, above)


func _call(clips: Array[AudioStream], head: Vector3, level: float) -> void:
	bird.stream = clips[rng.randi() % clips.size()]
	bird.volume_db = BIRD_DB + linear_to_db(level) + rng.randf_range(-3.0, 1.0)
	bird.pitch_scale = rng.randf_range(0.94, 1.06)
	bird.position = perch(head, rng, terrain)
	bird.play()


static func shore_near(head: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var nearest := INF
	for toward in Terrain.SHORES:
		var out := Vector3(cos(toward), 0.0, sin(toward))
		var side := Vector3(-out.z, 0.0, out.x)
		var at := out * ((Terrain.SIZE * 0.5 + SHORE_OFF) / maxf(absf(out.x), absf(out.z))) + side * clampf(head.dot(side), -SHORE_ALONG, SHORE_ALONG) + Vector3.UP * Terrain.LAKE
		if at.distance_squared_to(head) < nearest:
			nearest = at.distance_squared_to(head)
			best = at
	return best


## The middle, over its ground, of the crown whose leaves stand nearest `head`.
static func crown_near(head: Vector3, crowns: PackedVector4Array) -> Vector3:
	var best := Vector3.INF
	var nearest := INF
	for c in crowns:
		var off := Vector2(c.x - head.x, c.z - head.z).length() - c.w
		if off < nearest:
			nearest = off
			best = Vector3(c.x, c.y, c.z)
	return best


static func perch(head: Vector3, from: RandomNumberGenerator, land: Terrain) -> Vector3:
	var way := Vector2.from_angle(from.randf() * TAU) * from.randf_range(AWAY.x, AWAY.y)
	var at := Vector3(head.x + way.x, 0.0, head.z + way.y)
	at.y = land.height_at(at.x, at.z) + from.randf_range(PERCH.x, PERCH.y)
	return at


func _on_edit() -> void:
	since_edit = 0.0
