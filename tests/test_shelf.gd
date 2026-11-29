extends "res://../tests/support/suite.gd"

var dir := ""
var now := 1_800_000_000


func _run() -> void:
	_backups_keep_each_age_through_hours_of_building()
	_backups_after_a_pause_give_the_last_garden()
	dir = OS.get_user_data_dir().path_join("cairnfold-shelf-%d" % OS.get_process_id())
	boot_main({"garden": dir})
	await process_frame
	main.world.limit = INF
	main.world.shelf.clock = func() -> int: return now
	await process_frame
	_starting_builds_rebuild_whole()
	_dioramas_show_the_builds()
	await _picking_gardens_and_backups()
	await _taking_a_garden_off_the_shelf()
	await _a_full_shelf_makes_room_once_one_is_taken()
	for at in [dir.path_join(Shelf.TAKEN), dir]:
		for f in DirAccess.get_files_at(at):
			DirAccess.remove_absolute(at.path_join(f))
		DirAccess.remove_absolute(at)
	finish()


## An edit a minute for four hours: each age is offered a backup at most a backup's spacing past it, from a handful of files.
func _backups_keep_each_age_through_hours_of_building() -> void:
	var times := []
	var most := 0
	var late := {}
	for step in range(0, 4 * 3600, 60):
		var t := now + step
		if times.is_empty() or t - times.back() >= Shelf.EVERY:
			times.append(t)
			times = Shelf.kept(times, t)
		most = maxi(most, times.size())
		var offered := Shelf.offer(times, t)
		for minutes in Shelf.BACKUPS:
			var window := Shelf.EVERY if minutes * 60 < Shelf.SPAN else Shelf.SPAN + Shelf.EVERY
			if step < minutes * 60 + window:
				continue
			var age: int = t - offered.get(minutes, -INF)
			if age < minutes * 60 or age > minutes * 60 + window:
				late[minutes] = [step, age]
	check(late.is_empty(), "through four hours of building each age is offered a backup that old or a little older: %s" % late)
	check(most <= 8, "at most eight backups are kept at once, not one per five minutes: %d" % most)


func _backups_after_a_pause_give_the_last_garden() -> void:
	var times := []
	for step in range(0, 1800, Shelf.EVERY):
		times.append(now + step)
		times = Shelf.kept(times, now + step)
	var later := now + 1800 + 3 * 3600
	var offered := Shelf.offer(Shelf.kept(times, later), later)
	check(offered.get(5) == times.back(), "after a long pause, five minutes back is the garden as it was last left: %s" % offered)
	check(offered.values().size() == Shelf.kept(times, later).size() and offered.values().size() == 2, "the session's first backup stays for the longer ages, and none is offered twice: %s" % offered)


func _starting_builds_rebuild_whole() -> void:
	var world := main.world
	for name: String in Shelf.STARTS:
		var snap := Shelf.start(name, world.terrain, world.format())
		check(world.restore_whole(snap), "starting build %s rebuilds whole" % name)
		check(world.state.walls.size() >= 1 and _trees() >= 2, "starting build %s stands houses and trees: %d walls, %d trees" % [name, world.state.walls.size(), _trees()])
	world.restore({"format": world.format(), "seq": 0, "cmds": []})


const UNIT := AABB(-Vector3.ONE * 0.5, Vector3.ONE)


func _dioramas_show_the_builds() -> void:
	var world := main.world
	var lay := Diorama.layout(Shelf.start("hamlet", world.terrain, world.format()).cmds)
	var count := {}
	for p: Array in lay.parts:
		count[p[0]] = count.get(p[0], 0) + 1
	check(count.get(Diorama.Part.BLOCK) == 3 and count.get(Diorama.Part.PRISM) == 3, "the hamlet's diorama has its three houses under three roofs: %s" % count)
	check(count.get(Diorama.Part.CONE, 0) >= 2 and count.get(Diorama.Part.BALL, 0) >= 1, "and its trees and bush: %s" % count)
	var built := Diorama.build(lay, Color.GRAY)
	var drawn: Array = built.find_children("*", "MultiMeshInstance3D", false, false)
	check(drawn.size() == count.size() + 1, "a diorama draws its ground and one batch a kind of part: %d" % drawn.size())
	for mi: MultiMeshInstance3D in drawn:
		var unit := mi.multimesh.mesh.get_aabb()
		var flat := Vector2(unit.size.x, unit.size.z)
		check(is_equal_approx(unit.position.y, -0.5) and is_equal_approx(unit.size.y, 1.0) and flat.x <= 1.0001 and flat.y <= 1.0001 and flat.x > 0.9, "a diorama's part fills the unit block its transform sizes: %s" % unit)
	var plinth := Diorama.plinth(Color.GREEN, Color.GRAY).map(func(p: Array) -> AABB: return p[1] * UNIT)
	check(is_zero_approx(plinth[1].end.y) and plinth[0].end.y < plinth[1].end.y and plinth[0].size.x > plinth[1].size.x, "the meadow is the diorama's top, on a wider rim below it: %s" % [plinth])
	var outside: Array = lay.parts.filter(func(p: Array) -> bool:
		var box: AABB = p[1] * UNIT
		var far: Vector3 = (box.get_center() - lay.centre).abs() + box.size * 0.5
		return Vector2(far.x, far.z).length() > lay.radius)
	check(outside.is_empty(), "the garden fits on its diorama's meadow: %s" % [outside])
	built.free()
	var cottage: Dictionary = Shelf.start("cottage", world.terrain, world.format()).cmds[0]
	var storey: Dictionary = cottage.walls[0].duplicate(true)
	storey.on = PackedInt32Array(cottage.ids)
	var stacked := Diorama.layout([cottage, {"op": "wall", "ids": PackedInt32Array([cottage.ids[0] + 1]), "walls": [storey]}])
	var blocks: Array = stacked.parts.filter(func(p: Array) -> bool: return p[0] == Diorama.Part.BLOCK).map(func(p: Array) -> AABB: return p[1] * UNIT)
	check(blocks.size() == 2 and is_equal_approx(blocks[1].position.y, blocks[0].end.y), "a storey's diorama stands on the top of the house under it: %s" % [blocks])
	var empty := Diorama.layout([])
	check(empty.parts.is_empty(), "a blank garden's diorama is only meadow")
	var wall := wall_data({"points": PackedVector3Array([Vector3(-40, 0, 0), Vector3(40, 0, 0)]), "height": 2.0})
	var wide := Diorama.layout([{"op": "wall", "walls": [wall]}])
	check(wide.radius > 40.0, "a long wall's diorama is wide enough for it: %.1f m" % wide.radius)


func _picking_gardens_and_backups() -> void:
	var world := main.world
	var shelf := world.shelf
	var people: SessionWheel = main.rig.right.people
	check(shelf.dir == dir and shelf.current == 1 and world.save_path == shelf.path(1), "a played garden is the shelf's first")
	main.flora_tool.place("tree", world.terrain.ground(3, -4))
	await _kept()
	check(FileAccess.file_exists(shelf.path(1)) and shelf.backups.get(1, []).size() == 1, "its first change is kept and backed up")
	now += Shelf.EVERY + 60
	main.flora_tool.place("tree", world.terrain.ground(-3, -4))
	await _kept()
	check(shelf.backups[1].size() == 2, "a change five minutes on is backed up again")
	now += Shelf.EVERY
	var choices := people.choices("gardens")
	check(choices.slice(0, 3) == ["garden:1", "backup:5", "backup:10"], "the shelf opens on this garden, then its backups 5 and 10 minutes back: %s" % [choices])
	check(choices.slice(-4) == ["new"] + Shelf.STARTS.map(func(s: String) -> String: return "start:" + s), "then a new garden and the starting builds: %s" % [choices])
	people.activate("backup:10")
	await _opened()
	check(_trees() == 1, "going back ten minutes takes away the tree planted since: %d trees" % _trees())
	var newest: Variant = Shelf.read(shelf.backup_path(1, shelf.backups[1].back()))
	check(shelf.backups[1].size() == 3 and newest is Dictionary and newest.cmds.filter(func(c: Dictionary) -> bool: return c.op == "plant").size() == 2, "and the garden it was is backed up first, so it can be had again")
	people.activate("backup:5")
	await _opened()
	check(_trees() == 2, "which five minutes back now holds: %d trees" % _trees())
	people.activate("new")
	await _opened()
	check(shelf.current == 2 and _trees() == 0 and world.state.walls.is_empty(), "a new garden is blank")
	people.activate("start:hamlet")
	await _opened()
	check(shelf.current == 3 and world.state.walls.size() == 3, "a starting build opens as a garden of its own: %d walls" % world.state.walls.size())
	var trees := _trees()
	main.flora_tool.place("tree", world.terrain.ground(-12, 4))
	await _kept()
	check(_trees() == trees + 1, "and takes what is built on it: %d trees" % _trees())
	var again := Shelf.open(dir)
	check(again.gardens == [1, 2, 3] and again.current == 3, "the shelf reads back as it was kept, on the garden open: %s, %d" % [again.gardens, again.current])
	people.activate("garden:2")
	await _opened()
	main.flora_tool.place("tree", world.terrain.ground(5, 5))
	await until(func() -> bool: return main.world.answered(), "the change is in the garden")
	people.activate("garden:1")
	await _opened()
	check(shelf.current == 1 and _trees() == 2 and world.state.walls.is_empty(), "the first garden is picked back as it was left")
	var left: Variant = Shelf.read(shelf.path(2))
	check(left is Dictionary and left.cmds.size() == 1, "a change made just before leaving a garden is kept in it, not in the next")
	var broken: Dictionary = Shelf.read(shelf.path(3))
	broken.cmds.append({"op": "plant", "kind": "no such plant", "seed": 1, "seq": 1, "by": 1})
	Main.replace_file(ProjectSettings.globalize_path(shelf.path(3)), var_to_bytes(broken))
	people.activate("garden:3")
	await _opened()
	check(FileAccess.file_exists(shelf.path(3) + ".bad") and shelf.current == 3, "a garden that opens only in part has its file moved aside before it is kept again")
	people.activate("garden:1")
	await _opened()
	now += 3600
	check(people.choices("gardens").has("backup:60"), "an hour on, the shelf offers this garden an hour back: %s" % [people.choices("gardens")])
	var icon := people.icon("backup:5")
	check(icon != null and icon.find_children("*", "MultiMeshInstance3D", false, false).size() >= 2, "a backup shows as a diorama of its garden")
	icon.free()


## On the gardens dial the trigger takes the garden at the top away with its backups, and undo puts it back.
func _taking_a_garden_off_the_shelf() -> void:
	var world := main.world
	var shelf := world.shelf
	var hand: Hand = main.rig.right
	var trees := _trees()
	var files := Shelf.files_of(dir, 3)
	check(files.has("3.save") and files.has("3.save.bad") and files.any(func(f: String) -> bool: return f.ends_with(".backup")), "the garden to take has its file, its backup and its file set aside: %s" % [files])
	var wheel := Controls.key("wheel", "right_hand")
	await open_leaf(hand, wheel, "gardens")
	check(hand.on_gardens_dial() and hand.dial.choices.size() == hand.people.choices("gardens").size(), "the people slot's last leaf opens the gardens dial")
	await twist_dial(hand, hand.people.choices("gardens").find("garden:3") - hand.dial.start)
	check(hand.people.choices("gardens")[hand.dial.pick] == "garden:3", "a twist brings the third garden to the top")
	var size := hand.dial.choices.size()
	await _press(Controls.key("tool", "right_hand"))
	check(shelf.gardens == [1, 2] and not "garden:3" in hand.people.choices("gardens"), "the trigger takes the garden at the top off the shelf: %s" % [shelf.gardens])
	check(Shelf.files_of(dir, 3).is_empty() and Shelf.files_of(dir.path_join(Shelf.TAKEN), 3) == files, "its file, backups and set-aside file go with it: %s" % [Shelf.files_of(dir, 3)])
	check(hand.dial != null and hand.dial.choices.size() == size - 1, "the dial stays open, one choice fewer: %d" % hand.dial.choices.size())
	check(shelf.current == 1 and _trees() == trees, "the garden open is left as it was")
	check(not hand.people.take("garden:1") and not hand.people.take("backup:5") and not hand.people.take("new"), "only a garden other than the one open can be taken")
	await _press(Controls.key("undo", "left_hand"))
	check(shelf.gardens == [1, 2, 3] and Shelf.files_of(dir, 3) == files, "undo on the dial puts the garden back with its backups: %s" % [Shelf.files_of(dir, 3)])
	check(hand.people.choices("gardens")[hand.dial.pick] == "garden:3", "back at the top of the dial")
	check(_trees() == trees and world.state.groups.size() > 0, "undo on the dial undoes the taking, not the garden's last change: %d trees" % _trees())
	Buttons.injected.erase(wheel)
	await frames(2)
	check(hand.dial == null and not hand.on_gardens_dial() and shelf.current == 1, "letting go after a taking opens nothing")
	await open_leaf(hand, wheel, "gardens")
	await twist_dial(hand, hand.people.choices("gardens").find("garden:2") - hand.dial.start)
	await _press(Controls.key("tool", "right_hand"))
	Buttons.injected.erase(wheel)
	await frames(2)
	check(shelf.gardens == [1, 3] and shelf.fresh() == 4, "a garden taken keeps its id from the next new one, so it can still be put back")
	await open_leaf(hand, wheel, "gardens")
	await _press(Controls.key("undo", "left_hand"))
	Buttons.injected.erase(wheel)
	await frames(2)
	check(shelf.gardens == [1, 2, 3] and Shelf.open(dir).gardens == [1, 2, 3], "and is put back by undo when the dial next opens")


func _a_full_shelf_makes_room_once_one_is_taken() -> void:
	var world := main.world
	var shelf := world.shelf
	var people: SessionWheel = main.rig.right.people
	while not shelf.full():
		shelf.add(var_to_bytes(Shelf.start("cottage", world.terrain, world.format())))
	var choices := people.choices("gardens")
	var fresh := func(c: String) -> bool: return c == "new" or c.begins_with("start:")
	check(not choices.any(fresh), "a full shelf offers no new garden: %s" % [choices])
	check(choices.size() == Shelf.MOST + shelf.offered().size(), "but every garden on it: %d" % choices.size())
	check(people.take("garden:2"), "a garden comes off a full shelf")
	var open := shelf.current
	people.activate("garden:2")
	await _opened()
	check(shelf.current == open and not 2 in shelf.gardens, "a dial that still shows a garden taken opens nothing for it")
	check(people.choices("gardens").filter(fresh) == ["new"] + Shelf.STARTS.map(func(s: String) -> String: return "start:" + s), "and the shelf offers a new garden and the starting builds again: %s" % [people.choices("gardens")])
	check(people.put_back() == "garden:2" and not people.choices("gardens").any(fresh), "undone, the shelf is full again")
	people.take("garden:2")
	people.activate("start:tower")
	await _opened()
	check(shelf.full() and shelf.current == Shelf.MOST + 1 and world.state.walls.size() == 2, "the room a taking makes opens a starting build: garden %d" % shelf.current)
	check(people.put_back() == "" and shelf.gardens.size() == Shelf.MOST and Shelf.files_of(dir.path_join(Shelf.TAKEN), 2).has("2.save"), "a garden taken stays aside while the shelf it would go back to is full")
	var again := Shelf.open(dir)
	check(not 2 in again.gardens and Shelf.files_of(dir, 2).is_empty() and DirAccess.get_files_at(dir.path_join(Shelf.TAKEN)).is_empty(), "a garden taken is gone for good once the shelf opens again: %s" % [again.gardens])


func _press(button: String) -> void:
	Buttons.injected[button] = true
	await frames(2)
	Buttons.injected.erase(button)
	await frames(2)


func _kept() -> void:
	await until(func() -> bool: return main.world.answered(), "the change is in the garden")
	await flushed()


func _opened() -> void:
	await until(func() -> bool: return main.world.idle(), "the garden opens")
	await flushed()


func _trees() -> int:
	return main.world.state.groups.values().filter(func(g: Dictionary) -> bool: return g.kind == "tree").size()
