extends "res://../tests/support/booted.gd"

var world: World
var dir := ""


func _run() -> void:
	await process_frame
	world = main.world
	dir = OS.get_user_data_dir().path_join("cairnfold-wipe-%d" % OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(dir)
	world.load_from(dir.path_join("garden.save"))
	await _build()
	await _letting_go_early_wipes_nothing()
	await _a_wipe_empties_every_layer_and_undo_brings_it_all_back()
	_a_visitor_wipes()
	_a_wipe_someone_built_on_stays()
	await _a_bare_meadow_wipes_without_drawing_its_scenery()
	_the_meadow_goes_bare_and_back_whole()
	await _a_wipe_leaves_no_placed_thing_here_or_for_a_visitor()
	await _a_wipe_is_taken_over_two_frames_and_what_follows_waits()
	await _a_garden_is_rebuilt_over_frames_and_what_follows_waits()
	await _settled()
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)
	finish()


func _settled() -> void:
	main.water_tool.settle()
	await process_frame
	await flushed()


func _picture() -> String:
	var d := world.digest()
	d.erase("seq")
	return var_to_str(d)


## Sequence numbers go on counting through a wipe and its undo.
func _kept() -> PackedByteArray:
	var snap: Dictionary = bytes_to_var(FileAccess.get_file_as_bytes(world.save_path))
	for c: Dictionary in snap.cmds:
		c.erase("seq")
	snap.erase("seq")
	return var_to_bytes(snap)


func _build() -> void:
	await play([
		{"op": "place", "x": 0, "z": 8},
		{"op": "wall", "points": [[-6, -2], [-1, -3]], "seconds": 0.3},
		{"op": "tree", "x": -6, "z": 4},
		{"op": "paint", "tool": "flowers", "points": [[6, 4], [7, 4]], "radius": 1.0, "seconds": 0.3},
		{"op": "pave", "points": [[3.5, -6], [3.5, 1]], "radius": 0.8, "seconds": 0.3},
		{"op": "paint", "tool": "stone", "points": [[-9, 6], [-6, 6]], "radius": 1.5, "seconds": 0.3},
		{"op": "sculpt", "x": -12, "z": 2, "lift": 1.5, "radius": 3, "seconds": 0.3},
		{"op": "dig", "x": 12, "z": 10, "seconds": 1.0},
		{"op": "colour", "hand": "left", "element": "roof", "swatch": 3, "seconds": 0.3},
		{"op": "delete", "x": 30, "z": 0},
	])
	await _settled()
	var s := world.state
	check(s.walls.size() == 1 and s.paths.size() == 1 and s.grounds.size() == 1 and s.groups.size() == 3 and s.ponds.size() == 1 and world.sculpted, "the garden holds a wall, a path, stone, a tree, flowers, shaped ground and a pond: %s" % [s.keys().map(func(k: String) -> int: return s[k].size())])


func _letting_go_early_wipes_nothing() -> void:
	var seq := world.seq
	var picture := _picture()
	await play([{"op": "wipe", "seconds": 1.5}])
	check(world.seq == seq and _picture() == picture, "letting go before the charge is full wipes nothing")
	await play([{"op": "wipe", "seconds": 3.0, "dir": [0, -1, -1]}])
	check(world.seq == seq and _picture() == picture, "nor does holding the trigger at the ground")
	check(not main.delete_tool.busy(), "and no charge is left behind")


func _a_wipe_empties_every_layer_and_undo_brings_it_all_back() -> void:
	var before := _kept()
	var picture := _picture()
	var season := world.palette.season
	var seq := world.seq
	await play([{"op": "wipe", "seconds": 2.5}])
	await _settled()
	check(world.seq == seq + 1, "a full charge wipes in one command")
	var s := world.state
	check(s.walls.is_empty() and main.tool.walls.is_empty(), "no walls stand")
	check(s.paths.is_empty() and s.grounds.is_empty(), "no paths or stone are laid")
	check(main.world.marks.laid.get_data().count(0) == main.world.marks.laid.get_data().size(), "and the ground shows no wear from them")
	check(s.groups.keys() == [0], "no planted groups are left")
	check(s.ponds.is_empty() and main.water.ponds.is_empty(), "no ponds hold water")
	check(not world.sculpted and main.world.terrain.read(Terrain.ALL) == Terrain.base_heights(), "the ground lies as it first did")
	var flora: Flora = main.flora_tool.flora
	var meadow: Array = flora.groups[0]
	check(meadow.all(func(p: Flora.Plant) -> bool: return p.shown() == (p.pool == flora.grass)), "of the meadow's own plants only its grass stands")
	check(flora.grass.size() == flora.grass.kept and flora.flowers.size() == flora.flowers.kept and flora.trunks.size() == flora.trunks.kept, "and nothing painted or planted")
	var terrain: Terrain = world.terrain
	check(terrain.first() and terrain._steep == terrain._steeps(), "the ground's steepness is the first ground's")
	check([flora.grass, flora.flowers].all(func(pool: Flora.Pool) -> bool: return range(pool.kept).all(func(i: int) -> bool: return pool.plants[i].rock == terrain.rock_at(pool.plants[i].anchor.x, pool.plants[i].anchor.z))), "each meadow plant stands on rock or off it as the ground has it")
	var cover := flora.grass.cover
	cover.flush(flora.grass)
	var flushed := cover.image.get_data()
	cover._whole = true
	cover.flush(flora.grass)
	check(cover.image.get_data() == flushed, "the grass's far cover is what a whole repaint draws")
	check(flora.grass._painted_grid.is_empty() and flora.flowers._painted_grid.is_empty(), "only the meadow's own plants are found near")
	check(world.palette.season == season, "the garden keeps its season")
	var wiped := _picture()
	await play([{"op": "press", "button": "dpad_down"}])
	await _settled()
	check(world.seq == seq + 2 and _picture() == picture, "one undo brings the whole garden back")
	check(_kept() == before, "and keeps it exactly as it was kept before the wipe")
	await play([{"op": "press", "button": "A"}])
	await _settled()
	check(_picture() == wiped, "redo wipes it again")
	world.restore({"seq": 0, "cmds": []})
	world.load_from(world.save_path)
	check(_picture() == wiped, "the wiped garden is kept and loads back bare")


func _wipe(by: int) -> void:
	world._order({"op": "wipe"}, by)
	world.settle()


func _a_visitor_wipes() -> void:
	world._order({"op": "plant", "kind": "tree", "seed": 4, "at": main.world.terrain.ground(-8, 6)}, 1)
	var seq := world.seq
	_wipe(2)
	check(world.seq == seq + 1 and world.state.groups.keys() == [0], "the host applies a visitor's wipe")


func _a_wipe_someone_built_on_stays() -> void:
	_wipe(1)
	var wall := order_wall(2)
	var seq := world.seq
	world._order({"op": "undo"}, 1)
	check(world.seq == seq and world.state.walls.keys() == [wall], "the host's undo leaves a wipe a visitor has since built on, and every step of theirs before it")
	world._order({"op": "undo"}, 2)
	check(world.state.walls.is_empty(), "while the visitor still takes back their own wall")


func _scenery_draws(flora: Flora) -> int:
	return flora.flowers.draws + flora.trunks.draws + flora.foliage.draws + flora.bushes.draws + flora.moss.draws


## Showing or hiding the meadow's scenery plant by plant held a Steam Deck's frame for 110 to 165 ms: each of these
## draws it whole, at most once a pool.
func _drawn_whole(flora: Flora, change: Callable, what: String) -> void:
	var draws := _scenery_draws(flora)
	change.call()
	check(_scenery_draws(flora) - draws <= 5, "%s draws the meadow's scenery whole: %d draws" % [what, _scenery_draws(flora) - draws])


func _the_meadow_goes_bare_and_back_whole() -> void:
	var flora: Flora = main.flora_tool.flora
	world.restore({"seq": world.seq, "cmds": []})
	var full := world.snapshot()
	var full_picture := _picture()
	var full_units := world.units.duplicate()
	var shown := func() -> bool: return flora.groups[0].all(func(p: Flora.Plant) -> bool: return p.shown() and p.drawn)
	var bare_now := func() -> bool: return flora.groups[0].all(func(p: Flora.Plant) -> bool: return p.shown() == (p.pool == flora.grass) and p.drawn == p.shown())
	check(shown.call(), "the whole meadow stands")
	_drawn_whole(flora, func() -> void: _wipe(1), "wiping it")
	check(bare_now.call() and world.state.groups[0].hidden.size() == flora.meadow_scenery.size(), "a wipe leaves only its grass")
	var bare := world.snapshot()
	var bare_picture := _picture()
	var bare_units := world.units.duplicate()
	_drawn_whole(flora, func() -> void:
		world._order({"op": "undo"}, 1)
		world.settle(), "undoing the wipe")
	check(shown.call() and _picture() == full_picture and world.units == full_units, "undoing it brings the whole meadow back")
	_drawn_whole(flora, func() -> void: world.restore(bare), "opening a bare garden")
	check(bare_now.call() and _picture() == bare_picture and world.units == bare_units, "a bare garden opens bare")
	_drawn_whole(flora, func() -> void: world.restore(bare), "opening a bare garden again")
	check(bare_now.call() and _picture() == bare_picture, "and opens bare again")
	_drawn_whole(flora, func() -> void: world.restore(full), "opening a whole meadow from a bare one")
	check(shown.call() and _picture() == full_picture and world.units == full_units, "a whole meadow opens whole")
	var tree: int = flora.meadow_trees[0]
	_wipe(1)
	world._order({"op": "show", "plants": {0: PackedInt32Array([tree])}, "on": true}, 1)
	var kept_tree := world.snapshot()
	var tree_picture := _picture()
	world.restore(full)
	world.restore(kept_tree)
	check(_picture() == tree_picture and flora.groups[0][tree].shown(), "a bare garden with one meadow tree shown again opens with it")
	world.restore({"seq": world.seq, "cmds": []})


## Showing a bare meadow's scenery only to hide it again, and repainting all its grass, held a Steam Deck's frame.
func _a_bare_meadow_wipes_without_drawing_its_scenery() -> void:
	var flora: Flora = main.flora_tool.flora
	var cover := flora.grass.cover
	_wipe(1)
	var hidden: Dictionary = world.state.groups[0].hidden.duplicate()
	check(hidden.size() == flora.meadow_scenery.size() and not world.units.has("tree") and not world.units.has("bush"), "a wipe hides all the meadow's scenery and counts none of it")
	var picture := _picture()
	var units := world.units.duplicate()
	_drawn_whole(flora, func() -> void: _wipe(1), "wiping a bare garden")
	check(not cover._whole, "and does not repaint all the grass's cover")
	world._order({"op": "show", "plants": {0: PackedInt32Array([flora.meadow_trees[0]])}, "on": true}, 1)
	await play([{"op": "paint", "tool": "grass", "points": [[4, -10], [8, -10]], "radius": 1.5, "seconds": 0.3}])
	await _settled()
	check(flora.grass.size() > flora.grass.kept and flora.groups[0][flora.meadow_trees[0]].shown(), "grass is painted and a meadow tree shown")
	cover.flush(flora.grass)
	_wipe(1)
	check(_picture() == picture and world.units == units and world.state.groups[0].hidden == hidden, "a wipe after a meadow tree is shown and grass painted leaves the bare meadow as it was")
	cover.flush(flora.grass)
	var flushed := cover.image.get_data()
	cover._whole = true
	cover.flush(flora.grass)
	check(cover.image.get_data() == flushed, "and its grass's cover as a whole repaint draws it")


func _place_everything() -> void:
	world.restore({"seq": world.seq, "cmds": []})
	await _build()
	await play([
		{"op": "stairs", "a": [-20, 0, -12], "b": [-14, 0, -12], "ground": true, "seconds": 0.3},
		{"op": "easel", "x": 10, "z": -6},
		{"op": "boulder", "x": -14, "z": 14, "seed": 4409, "scale": 1.2},
		{"op": "fit", "what": "decoration", "x": 16, "z": -14},
		{"op": "mirror", "x": 2, "z": 4},
	])
	await _settled()
	var s := world.state
	var empty: Array = s.keys().filter(func(k: String) -> bool: return s[k].is_empty())
	check(empty.is_empty() and s.groups.size() > 1 and world.sculpted and main.mirror_tool.standing(), "one of every placeable kind stands; empty: %s" % [empty])


func _nothing_placed_remains(who: String) -> void:
	await _settled()
	var s := world.state
	var left: Array = s.keys().filter(func(k: String) -> bool: return not s[k].is_empty() and k != "groups")
	check(left.is_empty() and s.groups.keys() == [0] and not world.sculpted, "%s: a wipe leaves nothing in the garden's lists: %s" % [who, left])
	check(main.tool.walls.is_empty() and main.easels.easels.is_empty() and main.boulders.boulders.is_empty() and main.water.ponds.is_empty(), "%s: nor anything built standing" % who)
	check(not main.mirror_tool.standing(), "%s: and the mirror is gone with the rest" % who)


func _a_wipe_leaves_no_placed_thing_here_or_for_a_visitor() -> void:
	await _place_everything()
	_wipe(1)
	await _nothing_placed_remains("the host")
	await _place_everything()
	var real := main.multiplayer.multiplayer_peer
	var client := ENetMultiplayerPeer.new()
	client.create_client("127.0.0.1", 9)
	main.multiplayer.multiplayer_peer = client
	world._commit({"op": "wipe", "seq": world.seq + 1, "by": 1})
	await until(func() -> bool: return world.idle(), "the visitor applies the host's wipe")
	await _nothing_placed_remains("a visitor")
	client.close()
	main.multiplayer.multiplayer_peer = real


## The builds go in the frame of the command, the plants, ponds and ground in the next, and the queue holds until then.
func _a_wipe_is_taken_over_two_frames_and_what_follows_waits() -> void:
	await _place_everything()
	var flora: Flora = main.flora_tool.flora
	var planted: int = world.state.groups.size()
	var told: Array[String] = []
	var tell := func(cmd: Dictionary) -> void: told.append(cmd.op)
	world.applied.connect(tell)
	await process_frame
	var seq := world.seq
	world.submit({"op": "wipe"})
	check(world.seq == seq + 1 and main.tool.walls.is_empty() and world.state.walls.is_empty() and world.state.groups.keys() == [0], "the wipe's own frame takes the builds and empties the garden's lists")
	check(flora.groups.size() == planted and not main.water.ponds.is_empty() and not world.terrain.first(), "and leaves the plants, the ponds and the ground")
	check(not world.idle() and told.is_empty(), "so the garden is not idle, nor the wipe told as applied")
	await process_frame
	await process_frame
	check(flora.groups.keys() == [0] and main.water.ponds.is_empty() and world.terrain.first() and world.idle() and told == ["wipe"], "the next frame takes them")
	await _place_everything()
	await process_frame
	told.clear()
	seq = world.seq
	world.submit({"op": "wipe"})
	world.submit({"op": "undo"})
	check(world.seq == seq + 1 and flora.groups.size() == planted, "what is asked for after a wipe waits for its second frame")
	await until(func() -> bool: return world.idle(), "the undo runs")
	check(world.seq == seq + 2 and told[0] == "wipe" and told[-1] == "garden" and world.state.groups.size() == planted and world.sculpted, "and then brings the garden back")
	world.submit({"op": "wipe"})
	var wiped := world.snapshot()
	check(flora.groups.keys() == [0] and wiped.cmds.all(func(c: Dictionary) -> bool: return c.op in ["show", "season", "sky", "weather"]), "a snapshot asked for between a wipe's frames is of the garden once wiped: %s" % [wiped.cmds.map(func(c: Dictionary) -> String: return c.op)])
	await _place_everything()
	world.submit({"op": "wipe"})
	world.replay_order({"op": "season", "index": Palette.SUMMER, "by": 1, "seq": world.seq + 1})
	check(world.idle() and flora.groups.keys() == [0], "a recorded command is ordered in its own frame, once the wipe is whole")
	await _place_everything()
	world.submit({"op": "wipe"})
	world.digest()
	check(flora.groups.keys() == [0], "a digest reads the garden whole")
	world.applied.disconnect(tell)


## A garden with more of everything a rebuild spreads than one frame lays.
func _place_plenty() -> void:
	await _place_everything()
	var flora: Flora = main.flora_tool.flora
	for i in Budget.REBUILDS * 3:
		world._order({"op": "plant", "kind": "bush", "seed": i, "at": world.terrain.ground(-30 + i * 2, 30)}, 1)
	world._order({"op": "plant", "kind": "flowers", "seed": 5, "dabs": [[world.terrain.ground(-20, 24), 3.0, 200]]}, 1)
	world._order({"op": "plant", "kind": "grass", "seed": 6, "dabs": [[world.terrain.ground(20, 24), 3.0, 200]]}, 1)
	flora.grow_now()
	for g: int in world.state.groups:
		if g != 0 and world.state.groups[g].kind == "flowers":
			world._order({"op": "show", "plants": {g: PackedInt32Array([0, 1, 2])}, "on": false}, 1)
	var mown := PackedInt32Array(range(Budget.RESHOWS * 2 + 10))
	world._order({"op": "show", "plants": {0: mown}, "on": false}, 1)
	var corner := Rect2i(0, 0, 3, 3)
	var raised := PackedFloat32Array()
	raised.resize(9)
	raised.fill(1.25)
	world._order({"op": "heights", "cells": corner, "values": raised}, 1)
	await _settled()


## Every frame, how much of the garden came in it; the last once it is idle.
func _rebuilding() -> Array[Dictionary]:
	var flora: Flora = main.flora_tool.flora
	var out: Array[Dictionary] = []
	var now := func() -> Dictionary:
		var builds := 0
		for k: String in world.state:
			builds += world.state[k].size()
		return {"builds": builds, "hidden": world.state.groups[0].hidden.size(), "ground": world.terrain.heights_revision,
			"painted": flora.groups.keys().reduce(func(n: int, g: int) -> int: return n + (0 if world.state.groups[g].kind == "meadow" else flora.groups[g].filter(func(p: Variant) -> bool: return p != null).size()), 0),
			"worn": -world.marks._unworn.reduce(func(n: int, m: Object) -> int: return n + (m.row_ends.size() if m is PathLayout else 1), -world.marks._worn_rows)}
	var was: Dictionary = now.call()
	Budget.frame_deadline = true
	while not world.idle() and out.size() < 2000:
		await process_frame
		var is_now: Dictionary = now.call()
		var came := {}
		for k: String in is_now:
			came[k] = is_now[k] - was[k]
		out.append(came)
		was = is_now
	Budget.frame_deadline = false
	check(world.idle() and not flora.growing(), "the garden is rebuilt whole")
	return out


## All in one frame, a heavy garden coming back held a Steam Deck's frame for 80 ms.
func _a_garden_is_rebuilt_over_frames_and_what_follows_waits() -> void:
	await _place_plenty()
	var picture := _picture()
	var kept := world.snapshot()
	var told: Array[String] = []
	var tell := func(cmd: Dictionary) -> void: told.append(cmd.op)
	var few := func(frames: Array[Dictionary], what: String) -> void:
		var most := func(k: String) -> int: return frames.map(func(f: Dictionary) -> int: return f[k]).max()
		check(most.call("builds") <= Budget.REBUILDS and most.call("hidden") <= Budget.RESHOWS and most.call("ground") <= 1, "%s lays no more a frame than its counts: %d builds, %d hidden, %d bands of ground" % [what, most.call("builds"), most.call("hidden"), most.call("ground")])
		check(most.call("painted") <= Budget.REGROW_PLANTS + Budget.GROW_PLANTS and most.call("worn") <= Budget.GROUND_WEAR_ROWS, "%s grows and wears no more a frame than its counts: %d plants, %d rows" % [what, most.call("painted"), most.call("worn")])
	world.submit({"op": "wipe"})
	world.settle()
	world.applied.connect(tell)
	var seq := world.seq
	world.submit({"op": "undo"})
	world.submit({"op": "season", "index": Palette.SEASONS.size() - 1})
	world._keep_wait = 0.0
	check(world.seq == seq + 1 and not told.has("garden"), "a garden coming back is not told as applied, and what follows waits")
	var frames := await _rebuilding()
	few.call(frames, "an undo")
	check(told.count("garden") == 1 and told[-1] == "season" and world.seq == seq + 2, "then it is told once, and the next command runs: %s" % [told.slice(-3)])
	world._order({"op": "undo"}, 1)
	check(_picture() == picture, "and the garden is the one that was wiped")
	world.applied.disconnect(tell)
	world.submit({"op": "wipe"})
	world.settle()
	world.submit({"op": "undo"})
	await process_frame
	await process_frame
	var early := world.snapshot()
	check(world.idle() and early.cmds.size() == kept.cmds.size(), "a snapshot asked for on the way is of the whole garden")
	check(_picture() == picture, "which stands as if none had been asked for")
	var blackout := world.blackout
	world.blackout = func() -> bool: return true
	var loads := [0]
	var load := func() -> void: loads[0] += 1
	world.loaded.connect(load)
	world.swap({"seq": world.seq, "cmds": []})
	await until(func() -> bool: return world.idle(), "an empty garden opens")
	world.swap(kept)
	check(loads[0] == 1 and not world.idle(), "a garden opening is not loaded until it is whole")
	frames = await _rebuilding()
	few.call(frames, "a swap")
	check(loads[0] == 2 and _picture() == picture, "then it is loaded, as it was kept")
	world.loaded.disconnect(load)
	world.swap({"seq": world.seq, "cmds": []})
	await until(func() -> bool: return world.idle(), "an empty garden opens again")
	world.swap(kept)
	await process_frame
	await process_frame
	await process_frame
	world.drop_waiting()
	check(world.idle() and _picture() != picture and world.restore(kept) == kept.cmds.size() and _picture() == picture, "a garden left half laid stays so, and the next opens whole")
	world.swap({"seq": world.seq, "cmds": []})
	await until(func() -> bool: return world.idle(), "an empty garden opens once more")
	await flushed()
	world.swap(kept, func() -> void: pass)
	world.flush()
	check(bytes_to_var(FileAccess.get_file_as_bytes(world.save_path)).cmds.size() == kept.cmds.size(), "a garden the host opens is kept whole however soon the game quits")
	world.blackout = blackout
	var bad: Dictionary = kept.duplicate(true)
	bad.cmds.append({"op": "wipe", "seq": world.seq, "by": 1})
	bad.cmds.append({"op": "garden", "cmds": [], "seq": world.seq, "by": 1})
	bad.cmds.insert(0, {"op": 5})
	bad.cmds.append({"op": "end"})
	bad.cmds.append(5)
	check(world.restore(bad) == kept.cmds.size() and _picture() == picture, "a snapshot takes no garden away on the way, and what is no command is left out")
	world._show_sky(0.7)
	world._order({"op": "wipe"}, 1)
	world.settle()
	world._show_sky(0.3)
	world._order({"op": "undo"}, 1)
	world.settle()
	check(world.state.groups.size() > 1 and world.time == 0.3, "an undone wipe leaves the sky as it is: %s" % world.time)
