extends "res://../tests/support/suite.gd"


func _init() -> void:
	_a_house_packs_its_shape_and_openings()
	_an_open_loop_is_left_out()
	_a_dormer_window_lets_the_sun_in()
	_houses_apart_take_their_own_rows()
	_a_stack_of_storeys_spans_its_lowest_floor_to_its_highest_ceiling()
	_an_opening_is_marked_across_the_wall()
	_a_read_moves_clear_of_the_walls()
	_every_outer_face_reads_outside()
	_unlit_shells_draw_without_the_rooms()
	_changes_coalesce_into_one_pack()
	finish()


func _cell(packed: Dictionary, x: float, z: float) -> int:
	var c := Interior._texel_of(Vector2(x, z))
	return int(packed.field[(c.y * Interior.SIZE + c.x) * 4 + 3])


## Field channel 0: the distance inside the walls' centre line.
func _inside(packed: Dictionary, x: float, z: float) -> float:
	var c := Interior._texel_of(Vector2(x, z))
	return packed.field[(c.y * Interior.SIZE + c.x) * 4]


func _texel(packed: Dictionary, row: int, texel: int) -> Vector4:
	var at := (row * Interior.WIDTH + texel) * 4
	return Vector4(packed.data[at], packed.data[at + 1], packed.data[at + 2], packed.data[at + 3])


## A sun high over the archway's side: its light enters by the archway, never the window.
const OVER_ARCH := Vector3(0.0, 0.8, -0.6)


func _a_house_packs_its_shape_and_openings() -> void:
	var packed := Interior.pack(Lamps.Rooms.new([lit_house()]), OVER_ARCH)
	check(_cell(packed, 3.5, 0.0) == 1 and _cell(packed, 0.1, -2.4) == 1, "the house's cells name its row")
	check(_cell(packed, 3.5, 6.0) == 0 and _cell(packed, -4.0, 0.0) == 0, "the meadow round it names none")
	check(_texel(packed, 1, 0).x == 1.0, "of its two openings only the archway faces the sun: %s" % _texel(packed, 1, 0))
	check(_inside(packed, 3.5, 0.0) > 2.0 and _inside(packed, 0.5, 0.0) > 0.0 and _inside(packed, 0.5, 0.0) < 0.75, "the field runs to the walls' centre line: %.2f, %.2f" % [_inside(packed, 3.5, 0.0), _inside(packed, 0.5, 0.0)])
	check(_inside(packed, -0.5, 0.0) < 0.0, "and below zero past it: %.2f" % _inside(packed, -0.5, 0.0))
	var plane := _texel(packed, 1, 3)
	check(Vector2(plane.x, plane.y).is_equal_approx(Vector2(0.0, -1.0)), "the archway faces out of the house: %s" % plane)
	var size := _texel(packed, 1, 4)
	check(size.x > 0.5 and is_equal_approx(size.y, plane.w), "its head rounded across its width: %s, %s" % [plane, size])
	var lit := _lit(packed, Vector3(3.5, 1.0, -2.5) - OVER_ARCH * 1.2)
	var dark := _lit(packed, Vector3(1.0, 0.3, 1.5))
	check(lit < 0.0 and dark > 0.0, "a point on the floor whose way to the sun leaves through the archway is lit, one at the back is not: %.2f, %.2f" % [lit, dark])
	check(Interior.pack(Lamps.Rooms.new([lit_house()]), Vector3.UP).data[Interior.WIDTH * 4] == 0.0, "a sun straight overhead comes through no opening")


## The archway edge distance as interior.gdshaderinc reckons it, negative inside its outline.
func _lit(packed: Dictionary, p: Vector3) -> float:
	var across := _texel(packed, 1, 1)
	var up := _texel(packed, 1, 2)
	var plane := _texel(packed, 1, 3)
	var size := _texel(packed, 1, 4)
	var at := Vector2(p.dot(Vector3(across.x, across.y, across.z)) + across.w, p.dot(Vector3(up.x, up.y, up.z)) + up.w)
	var top := absf(size.y)
	var edge := maxf(absf(at.x) - plane.w, maxf(-at.y, at.y - size.x))
	var upper := Vector2(absf(at.x) - (plane.w - top), at.y - (size.x - top))
	if upper.x > 0.0 and upper.y > 0.0:
		edge = upper.length() - top
	return edge


func _an_open_loop_is_left_out() -> void:
	var packed := Interior.pack(Lamps.Rooms.new([lit_house(WallLayout.Cover.OPEN)]), OVER_ARCH)
	check(_cell(packed, 3.5, 0.0) == 0, "a loop open to the sky masks no sun")


func _a_dormer_window_lets_the_sun_in() -> void:
	var room := lit_house(WallLayout.Cover.ROOF, [Vector2(0.0, 1.5)])
	var windows := room.roof.dormer_windows()
	check(windows.size() == 1, "the dormer stands on the slope")
	if windows.is_empty():
		return
	var toward: Vector3 = (windows[0].out + Vector3.UP).normalized()
	var packed := Interior.pack(Lamps.Rooms.new([room]), toward)
	check(_texel(packed, 1, 0).x >= 1.0, "a sun before its front comes in through its window: %s" % _texel(packed, 1, 0))
	check(windows[0].at.y > room.roof.base, "up in the roof: %s" % windows[0].at)


func _houses_apart_take_their_own_rows() -> void:
	var a := lit_house()
	var b := lit_house(WallLayout.Cover.ROOF, [], Vector3(20, 0, 0))
	var packed := Interior.pack(Lamps.Rooms.new([a, b]), OVER_ARCH)
	check(_cell(packed, 3.5, 0.0) == 1 and _cell(packed, 23.5, 0.0) == 2, "apart, each house has its own row")


func _a_stack_of_storeys_spans_its_lowest_floor_to_its_highest_ceiling() -> void:
	var lower := lit_house()
	var upper := lit_house()
	lower.roof = null
	upper.roof = null
	upper.floor += 3.0
	upper.top += 3.0
	var packed := Interior.pack(Lamps.Rooms.new([lower, upper]), OVER_ARCH)
	var inside := Interior._texel_of(Vector2(3.5, 0.0)).y * Interior.SIZE + Interior._texel_of(Vector2(3.5, 0.0)).x
	check(is_equal_approx(packed.field[inside * 4 + 2], upper.top), "a column inside the storeys tops at the upper's ceiling")
	check(is_equal_approx(packed.field[inside * 4 + 1], lower.floor - Interior.BELOW), "and starts under the lower's floor")
	var set_in := lit_house(WallLayout.Cover.ROOF, [], Vector3(2.0, 0.0, 0.0))
	set_in.roof = null
	set_in.floor += 3.0
	set_in.top += 3.0
	packed = Interior.pack(Lamps.Rooms.new([lower, set_in]), OVER_ARCH)
	check(not (is_equal_approx(packed.field[inside * 4 + 2], set_in.top) and is_equal_approx(packed.field[inside * 4 + 1], lower.floor - Interior.BELOW)), "a storey set in from the walls below keeps its own height")


func _an_opening_is_marked_across_the_wall() -> void:
	var room := lit_house()
	check(not room.portals.is_empty(), "the house has an opening")
	if room.portals.is_empty():
		return
	var at: Vector3 = room.portals[0].at
	var out: Vector3 = room.portals[0].out
	var packed := Interior.pack(Lamps.Rooms.new([room]), OVER_ARCH)
	check(_mark(packed, Vector2(at.x, at.z)) > 0.0, "the wall at the opening is marked")
	var side := Vector2(-out.z, out.x)
	var half: float = room.portals[0].half
	check(_mark(packed, Vector2(at.x, at.z) + side * half) > 0.0, "out to its jambs")
	check(_mark(packed, Vector2(at.x, at.z) + side * (half + Interior.STEP * 2.5)) == 0.0, "and no further along the wall")
	var t := Interior._texel_of(Vector2(at.x, at.z))
	check(roundi(packed.field[(t.y * Interior.SIZE + t.x) * 4 + 3]) == 1, "the mark leaves its row")


func _mark(packed: Dictionary, p: Vector2) -> float:
	var t := Interior._texel_of(p)
	var a: float = packed.field[(t.y * Interior.SIZE + t.x) * 4 + 3]
	return a - floorf(a)


## Where a read of the light volumes starting at `p` off a face along `n`, of a stone whose foot stands at `foot`, lands, as
## room_read (interior.gdshaderinc) takes it.
func _read(moves: PackedFloat32Array, p: Vector3, n := Vector3.ZERO, foot := 0.0) -> Vector3:
	var c := Interior._texel_of(Vector2(p.x, p.z))
	var at := (c.y * Interior.SIZE + c.x) * 4
	var by := Vector3(moves[at], 0.0, moves[at + 1])
	var outer := moves[at + 3] < -1000.0
	if outer and n.dot(by) >= 0.65:
		return p + by
	if moves[at + 2] <= moves[at + 3] or foot >= moves[at + 2] or (outer and by.length_squared() <= 4.0):
		return p
	if outer:
		return p - by * 0.6
	return Vector3(p.x + by.x, maxf(minf(p.y, moves[at + 2] - 1.5), moves[at + 3]), p.z + by.z)


## The house's west wall stands along x = `at.x`, its archway in the north one at z = -2.5.
func _moves(at := Vector3.ZERO) -> Array:
	var rooms := Lamps.Rooms.new([lit_house(WallLayout.Cover.ROOF, [], at)])
	var packed := Interior.pack(rooms, OVER_ARCH)
	return [packed, Interior.moves(packed.field, rooms)]


func _a_read_moves_clear_of_the_walls() -> void:
	var made := _moves()
	var packed: Dictionary = made[0]
	var moves: PackedFloat32Array = made[1]
	var inner := _read(moves, Vector3(0.75, 1.5, 0.8), Vector3.RIGHT)
	check(absf(_inside(packed, inner.x, inner.z) - 1.0) <= 0.25, "a room's face reads a metre in from the wall: %s" % inner)
	var middle := _read(moves, Vector3(-0.1, 1.5, 0.8))
	check(_inside(packed, middle.x, middle.z) >= 0.75, "so does what lies in the wall: %s" % middle)
	var corner := _read(moves, Vector3(0.5, 1.5, -2.25))
	check(_inside(packed, corner.x, corner.z) >= 0.75, "in a corner, a metre from both: %s" % corner)
	var side := _read(moves, Vector3(-0.31, 1.5, 0.8), Vector3.UP)
	check(_inside(packed, side.x, side.z) >= 0.5, "a face of the outer half that looks along the wall reads the room: %s" % side)
	check(side.y == 1.5, "at its own height: %s" % side)
	var merlon := Vector3(-0.31, 9.0, 0.8)
	check(_read(moves, merlon, Vector3.UP, 8.5) == merlon, "but not over the room's ceiling")
	var boulder := Vector3(-0.8, 1.0, 0.8)
	for n: Vector3 in [Vector3.UP, Vector3.BACK, Vector3.RIGHT]:
		check(_read(moves, boulder, n) == boulder, "nor what stands before the wall, facing %s" % n)
	var outer := _read(moves, Vector3(-0.6, 3.5, 0.8), Vector3.LEFT)
	check(absf(-outer.x - 2.5) <= 0.25 and outer.y == 3.5, "the outside face reads well out of it, at its own height: %s" % outer)
	for p: Vector3 in [Vector3(3.5, 1.5, 0.0), Vector3(-1.5, 1.5, 0.8), Vector3(-20.0, 1.5, 0.0), Vector3(3.5, 1.5, -2.6)]:
		check(_read(moves, p) == p, "a read clear of the walls stays, as one across the archway: %s" % p)
	for at: Vector2 in [Vector2(0.75, 0.8), Vector2(1.5, -2.4)]:
		var c := Interior._texel_of(at)
		var texel := (c.y * Interior.SIZE + c.x) * 4
		var high := _read(moves, Vector3(at.x, 50.0, at.y))
		check(high.y <= packed.field[texel + 2] - 1.25, "a read by the wall keeps under the ceiling: %.2f under %.2f" % [high.y, packed.field[texel + 2]])
		var low := _read(moves, Vector3(at.x, -5.0, at.y))
		check(low.y >= packed.field[texel + 1] + 1.25, "and over the floor: %.2f over %.2f" % [low.y, packed.field[texel + 1]])


func _every_outer_face_reads_outside() -> void:
	for shift: float in [0.0, 0.05, 0.1, 0.15, 0.2]:
		var moves: PackedFloat32Array = _moves(Vector3(shift, 0.0, 0.0))[1]
		for start: float in [0.5, 0.86]:
			var out := _read(moves, Vector3(shift - start, 1.5, 0.8), Vector3.LEFT)
			check(shift - out.x > 1.5, "from a long stone's rounded corner to a sill's front, wherever the wall falls on the grid: %.2f out of a wall at %.2f reads at %s" % [start, shift, out])


func _unlit_shells_draw_without_the_rooms() -> void:
	var stone := Stones.small_material()
	stone.set_shader_parameter(&"window_glow", 3.0)
	var with := stone.shader
	Interior.lit = false
	check(stone.shader.code.contains("#define ROOMLESS"), "unlit, a shell's shader holds no room")
	check(stone.get_shader_parameter(&"window_glow") == 3.0, "and keeps what its material was given")
	Interior.lit = true
	check(stone.shader == with, "lit again, its own shader")


## A village's field takes the Frame 12 to 17 ms, hence the worker.
func _changes_coalesce_into_one_pack() -> void:
	var interior := Interior.new()
	check(not interior._next().is_valid(), "nothing to pack before any room")
	interior.enclose(Lamps.Rooms.new([lit_house()]))
	interior.to_light = OVER_ARCH
	var solve := interior._next()
	check(solve.is_valid() and not interior._next().is_valid(), "rooms and light changed between solves pack once")
	var out: Dictionary = solve.call() if solve.is_valid() else {}
	var c := Interior._texel_of(Vector2(3.5, 0.0))
	check(out.has("field") and out.field.get_format() == Image.FORMAT_RGBAH and out.field.get_pixel(c.x, c.y).a == 1.0, "the solve fills the house's row into the field")
	check(out.has("data") and out.data.get_pixel(0, 1).r == 1.0, "and its archway into the data, lit from the sun set after")
	interior.to_light = Vector3.UP
	solve = interior._next()
	out = solve.call() if solve.is_valid() else {}
	check(out.has("data") and not out.has("field"), "the light moving alone packs the rows, not the field")
