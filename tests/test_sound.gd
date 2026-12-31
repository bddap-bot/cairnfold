extends "res://../tests/support/suite.gd"

const TAIL := 3.0


func _init() -> void:
	_every_section_has_its_stems()
	_every_season_has_its_piece()
	_the_shown_season_fades_in_and_the_last_out()
	_every_effect_loads()
	_birds_keep_the_hour_and_the_ground()
	_the_lake_laps_at_the_nearer_shore()
	_leaves_rustle_in_the_nearest_crown()
	_the_tune_recedes_quickly_and_returns_slowly()
	finish()


func _every_section_has_its_stems() -> void:
	var manifest: Array = JSON.parse_string(FileAccess.get_file_as_string("res://audio/music.json"))
	check(manifest.size() >= 8, "%d music sections" % manifest.size())
	for s in manifest:
		var musical: float = s.beats * 60.0 / s.bpm
		for stem: String in s.stems:
			check(stem in Soundscape.STEMS, "%s's %s is a layer the mix sets" % [s.name, stem])
			var path := "res://audio/music/%s.%s.ogg" % [s.name, stem]
			var ogg: AudioStream = load(path)
			check(ogg != null, "%s loads" % path)
			if ogg != null:
				var len := ogg.get_length()
				check(len >= musical and len <= musical + TAIL + 0.1, "%s is %.2f s for %.2f s of music" % [path, len, musical])


func _every_season_has_its_piece() -> void:
	var manifest: Array = JSON.parse_string(FileAccess.get_file_as_string("res://audio/music.json"))
	var names := Palette.SEASONS.map(func(season: Dictionary) -> String: return season.name)
	for s in manifest:
		check(s.season in names, "%s belongs to %s, a season on the wheel" % [s.name, s.season])
	for season: Dictionary in Palette.SEASONS:
		var own := manifest.filter(func(s: Dictionary) -> bool: return s.season == season.name)
		check(own.size() >= 2, "%s's piece has %d sections" % [season.name, own.size()])
		for s: Dictionary in own:
			var festive: bool = "bells" in s.stems
			check(festive == season.winter, "%s %s the festive bells" % [s.name, "carries" if festive else "has none of"])
			check(s.stems.size() >= 3 and s.stems == Soundscape.STEMS.slice(0, s.stems.size()), "%s's stems %s lead off Soundscape.STEMS" % [s.name, s.stems])


func _the_shown_season_fades_in_and_the_last_out() -> void:
	var levels := PackedFloat32Array([0.0, 1.0, 0.0, 0.0, 0.0])
	for frame in 90:
		levels = Soundscape.faded(levels, 4, 1.0 / 60.0)
	check(absf(levels[4] - 0.5) < 0.01 and absf(levels[1] - 0.5) < 0.01, "1.5 s in, the two pieces cross at %s" % levels)
	for frame in 91:
		levels = Soundscape.faded(levels, 4, 1.0 / 60.0)
	check(levels == PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 1.0]), "3 s in, winter's piece alone plays: %s" % levels)


func _every_effect_loads() -> void:
	check(load("res://audio/meadow.ogg") != null, "meadow wind")
	check(load("res://audio/night.ogg") != null, "night bed")
	check(load("res://audio/leaves.ogg") != null, "leaves in the wind")
	for i in Soundscape.SONGS:
		check(load("res://audio/birds/song%d.ogg" % i) != null, "song %d" % i)
	for i in Soundscape.HOOTS:
		check(load("res://audio/birds/hoot%d.ogg" % i) != null, "hoot %d" % i)


func _birds_keep_the_hour_and_the_ground() -> void:
	var noon := Daylight.elevation(0.5)
	var midnight := Daylight.elevation(0.0)
	check(Soundscape.song_level(noon, 1.7, false) > 0.99, "songbirds sing at noon on the ground")
	check(Soundscape.night_level(noon, 1.7, false) == 0.0, "no crickets at noon")
	check(Soundscape.song_level(midnight, 1.7, false) == 0.0, "no songbirds at midnight")
	check(Soundscape.night_level(midnight, 1.7, false) > 0.99, "crickets at midnight")
	check(Soundscape.song_level(Daylight.elevation(0.25), 1.7, false) > 0.3, "a dawn chorus at sunrise")
	for elevation in [noon, midnight]:
		check(Soundscape.song_level(elevation, 30.0, false) == 0.0 and Soundscape.night_level(elevation, 30.0, false) == 0.0, "silent 30 m up at %.0f°" % elevation)
		check(Soundscape.song_level(elevation, 1.7, true) == 0.0 and Soundscape.night_level(elevation, 1.7, true) == 0.0, "silent under water at %.0f°" % elevation)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var land := Terrain.new()
	for head in [Vector3(0, 1.7, 0), Vector3(20, 31.7, -15)]:
		for i in 50:
			var at := Soundscape.perch(head, rng, land)
			var away := Vector2(at.x - head.x, at.z - head.z).length()
			var over := at.y - land.height_at(at.x, at.z)
			check(away >= Soundscape.AWAY.x - 0.01 and away <= Soundscape.AWAY.y + 0.01, "a bird %.1f m off across the ground" % away)
			check(over >= Soundscape.PERCH.x - 0.01 and over <= Soundscape.PERCH.y + 0.01, "a bird %.1f m over the ground" % over)
	check(Soundscape.song_level(noon, 12.0, false) > 0.2 and Soundscape.song_level(noon, 12.0, false) < 0.9, "fainter 12 m up")


func _the_lake_laps_at_the_nearer_shore() -> void:
	for toward in Terrain.SHORES:
		var head := Vector3(cos(toward), 0.0, sin(toward)) * 70.0
		var at := Soundscape.shore_near(head)
		check(at.distance_to(head) < 25.0, "from 70 m out toward a shore the lake laps %.0f m off" % at.distance_to(head))
		var past := maxf(absf(at.x), absf(at.z)) - Terrain.SIZE * 0.5
		check(past > -5.0 and past < Terrain.BANK and is_equal_approx(at.y, Terrain.LAKE), "it laps down the bank, %.1f m past the ground's edge" % past)


func _leaves_rustle_in_the_nearest_crown() -> void:
	var crowns := PackedVector4Array([Vector4(10, 4, 0, 2), Vector4(0, 3, -9, 4)])
	check(Soundscape.crown_near(Vector3(0, 1.7, 0), crowns) == Vector3(0, 3, -9), "the crown whose leaves are nearest, not its trunk")


func _the_tune_recedes_quickly_and_returns_slowly() -> void:
	var lead: float = Soundscape.BUILDING[1]
	check(Soundscape.eased(0.0, lead, 1.0) < lead * 0.7 and Soundscape.eased(lead, 0.0, 1.0) < lead * 0.7,
		"the tune recedes within a second of building and comes back over several: %.1f dB, then %.1f dB" % [Soundscape.eased(0.0, lead, 1.0), Soundscape.eased(lead, 0.0, 1.0)])
