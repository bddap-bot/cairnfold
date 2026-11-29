class_name Commands
extends RefCounted

## Every machine runs `clean` on every command it is handed, so a peer cannot wedge or corrupt a garden.

const OPS := ["stairs", "wall", "take", "reshape", "path", "ground", "plant", "show", "tree", "heights", "ponds", "season", "sky", "weather", "wipe", "garden", "batch", "easel", "paint", "unpaint", "sheet", "restone", "boulder", "decoration"]
## A player's batch carries BATCHED; the host's also PUTS and HOST_BATCHED, undoing takings and what water drowned.
const BATCHED := ["take", "reshape", "show"]
const HOST_BATCHED := ["heights", "ponds", "tree"]
const MAX_BATCH := 128
## Walls one stroke builds at most; their ids follow from the command's sequence number.
const MAX_PIECES := 8
const MAX_POINTS := 2048
const MAX_DABS := 2000
const MAX_STROKE := 4000
const MIN_ROOF_RADIUS := 0.5
## Metres: the longest wall, path or flight of stairs; the tools stop growing one there.
const MAX_LENGTH := 240.0
const STAIRS_SHORTEST := 0.3
const STROKE_LENGTH := MAX_LENGTH - 16.0
const GROWN_LENGTH := MAX_LENGTH - 0.01
const MAX_THINGS := 4000
const MAX_PONDS := 256
const MAX_STAMPS := 2000
const MAX_FITTINGS := 64
const MAX_CHIMNEYS := 8
const MAX_DORMERS := 8
const MAX_HATCHES := 8
const MAX_RUINS := 32
## Per thing one command, and per plant group one more for its hidden plants.
const MAX_SNAPSHOT := MAX_THINGS * 2 + 64
const MAX_SUPPORTS := 8
## By garden table; `paint` and a wall's `roof` also change, by the entries they name (`_reshape`).
const RESHAPES := {
	"walls": ["points", "height", "rise", "top", "finish", "wear", "foundation", "planks", "gable_end", "openings", "lanterns", "flags", "clutter", "ruins"],
	"stairs": ["rail", "a", "b", "width", "sag", "on", "carts", "train_at"],
	"boulders": ["at", "turn", "sink", "scale", "style"],
	"decorations": ["style", "at", "turn", "s", "lantern", "to"],
	"easels": ["at", "yaw"],
	"paths": ["surface", "clutter"],
}
## Per garden table, the field naming the builds an entry stands on, "" for the ground only: whatever stands on a
## build goes when it goes (`World._take`). Every table is named, so a new one cannot be left out of that.
const STANDS_ON := {"walls": "on", "stairs": "on", "decorations": "wall", "paths": "", "grounds": "", "groups": "", "ponds": "", "easels": "", "boulders": ""}

## In the order a snapshot rebuilds them.
const PUTS := {"stairs": "stairs", "paths": "path", "grounds": "ground", "walls": "wall", "easels": "easel", "decorations": "decoration", "boulders": "boulder"}
const ENVELOPE := ["op", "seq", "by", "token", "id"]

static func length(points: Variant) -> float:
	var total := 0.0
	for i in range(1, points.size()):
		total += Vector2(points[i].x - points[i - 1].x, points[i].z - points[i - 1].z).length()
	return total


static func _things(state: Dictionary) -> int:
	var n: int = PUTS.keys().reduce(func(sum: int, t: String) -> int: return sum + state[t].size(), 0)
	for g: Dictionary in state.groups.values():
		if g.kind != "meadow" and g.hidden.size() < g.size:
			n += 1
	return n


## `cmd` must have passed `clean`.
static func build_of(cmd: Dictionary) -> Dictionary:
	var out := cmd.duplicate(true)
	for k in ENVELOPE:
		out.erase(k)
	return out


static func _supports(on: Variant) -> bool:
	return typeof(on) == TYPE_PACKED_INT32_ARRAY and on.size() <= MAX_SUPPORTS and _unique(on)


## Drops what went while a player's command was on its way.
static func _standing(on: PackedInt32Array, state: Dictionary) -> PackedInt32Array:
	return PackedInt32Array(Array(on).filter(func(o: int) -> bool: return state.walls.has(o)))


static func _unique(ids: PackedInt32Array) -> bool:
	var seen := {}
	for id in ids:
		seen[id] = true
	return seen.size() == ids.size()


static func clean(cmd: Dictionary, state: Dictionary, from_host: bool, ground: Terrain) -> Dictionary:
	var op: Variant = cmd.get("op")
	if not op in OPS:
		return {}
	var out := {"op": op}
	for k in ["seq", "by"]:
		if from_host:
			if typeof(cmd.get(k)) != TYPE_INT:
				return {}
			out[k] = cmd[k]
	if typeof(cmd.get("token")) == TYPE_INT:
		out.token = cmd.token
	if ((op in PUTS.values() and op != "wall") or op == "plant") and from_host:
		if typeof(cmd.get("id")) != TYPE_INT or (PUTS.keys() + ["groups"]).any(func(t: String) -> bool: return t != "walls" and state[t].has(cmd.id)):
			return {}
		out.id = cmd.id
	if (op in PUTS.values() or op == "plant") and not from_host and _things(state) >= MAX_THINGS:
		return {}
	var ok := false
	match op:
		"stairs", "path", "decoration", "boulder":
			var entry: Variant = _whole(PUTS.find_key(op), cmd)
			ok = entry != null and (from_host or op != "decoration" or entry.wall < 0 or state.walls.has(entry.wall) and _holds(state.walls[entry.wall], entry.mount))
			if ok:
				out.merge(entry)
				if op == "stairs" and not from_host:
					out.on = _standing(out.on, state)
		"wall":
			var ws: Variant = cmd.get("walls")
			ok = ws is Array and ws.size() >= 1 and ws.size() <= MAX_PIECES
			if ok:
				out.walls = ws.map(_wall)
				ok = not out.walls.has(null)
			if ok and from_host:
				var ids: Variant = cmd.get("ids")
				ok = typeof(ids) == TYPE_PACKED_INT32_ARRAY and ids.size() == ws.size() and _unique(ids) and not Array(ids).any(func(id: int) -> bool: return state.walls.has(id))
				out.ids = ids
				# A build stands only on older ones, so what stands on what never loops.
				for i in (ws.size() if ok else 0):
					ok = ok and Array(out.walls[i].on).all(func(o: int) -> bool: return o < ids[i])
			elif ok:
				for w: Dictionary in out.walls:
					w.on = _standing(w.on, state)
		"take":
			var of: Variant = cmd.get("of")
			var ids: Variant = cmd.get("ids")
			ok = PUTS.has(of) and typeof(ids) == TYPE_PACKED_INT32_ARRAY and ids.size() >= 1 and ids.size() <= (MAX_PIECES if of == "walls" else 1) and _unique(ids) and Array(ids).all(func(id: int) -> bool: return state[of].has(id))
			out.of = of
			out.ids = ids
		"reshape":
			ok = RESHAPES.has(cmd.get("of")) and typeof(cmd.get("id")) == TYPE_INT and state[cmd.of].has(cmd.id) and cmd.get("data") is Dictionary
			if ok:
				out.of = cmd.of
				out.id = cmd.id
				out.data = _reshape(cmd.of, cmd.data, state[cmd.of][cmd.id])
				ok = out.data != null
			if ok and cmd.of == "easels" and not from_host:
				var others: Dictionary = state.easels.duplicate()
				others.erase(cmd.id)
				ok = Easels.room_at(out.data.get("at", state.easels[cmd.id].at), others)
		"ground":
			ok = _ground(cmd, out)
		"restone":
			ok = typeof(cmd.get("id")) == TYPE_INT and state.grounds.get(cmd.id, {}).has("style") and _stone_style(cmd.get("style"))
			out.id = cmd.get("id")
			out.style = cmd.get("style")
		"plant":
			ok = _plant(cmd, out, from_host)
		"show":
			ok = typeof(cmd.get("on")) == TYPE_BOOL and cmd.get("plants") is Dictionary and _show(cmd.plants, state, out)
			out.on = cmd.get("on")
		"tree":
			ok = _tree(cmd, state, out)
		"heights":
			ok = _heights(cmd, out) and _ponds(cmd, state, from_host, out)
		"ponds":
			var wet: Variant = cmd.get("wet", 0)
			ok = _ponds(cmd, state, from_host, out) and (from_host or out.has("put") and _pointed(out.put, state, ground))
			ok = ok and typeof(wet) == TYPE_INT and wet >= 0 and wet <= Terrain.ALL.get_area()
			out.wet = wet
		"season":
			var i: Variant = cmd.get("index")
			ok = typeof(i) == TYPE_INT and i >= 0 and i < Palette.SEASONS.size()
			out.index = i
		"sky":
			var t: Variant = cmd.get("time")
			var pace: Variant = cmd.get("pace")
			ok = typeof(t) == TYPE_FLOAT and t >= 0.0 and t <= 1.0 and typeof(pace) == TYPE_FLOAT and absf(pace) <= SkyTool.FASTEST
			out.time = t
			out.pace = pace
		"weather":
			var w := {}
			for k in Weather.KEYS:
				w[k] = cmd.get(k)
			ok = Weather.valid(w)
			out.merge(w)
		"wipe":
			ok = true
		"garden":
			var cmds: Variant = cmd.get("cmds")
			ok = from_host and cmds is Array and cmds.size() <= MAX_SNAPSHOT
			out.cmds = cmds
		"batch":
			ok = _batch(cmd, state, from_host, out, ground)
		"easel":
			ok = _easel(cmd, state, from_host, out)
		"paint":
			ok = _surface(cmd, state, out)
			if ok:
				out.stroke = Brushwork.clean(cmd.get("stroke"))
				var strokes: Array = state.easels[out.easel][surface(out)]
				ok = out.stroke != null and Brushwork.holds(strokes, 1, Brushwork.count(out.stroke), out.stroke.dabs)
		"unpaint":
			ok = _surface(cmd, state, out) and not state.easels[out.easel][surface(out)].is_empty()
		"sheet":
			var e: Variant = cmd.get("easel")
			ok = typeof(e) == TYPE_INT and state.easels.has(e)
			if ok:
				out.easel = e
				out.strokes = _strokes(cmd.get("strokes"))
				ok = out.strokes != null and (from_host or out.strokes.is_empty())
	return out if ok else {}


static func _holds(wall: Dictionary, mount: String) -> bool:
	match mount:
		"floor":
			return wall.has("roof")
		"deck":
			return wall.has("roof") and wall.roof.pitch <= 0.0
	return true


## `wall` -1 for none; `s` its place along its wall's foot; `lantern` the swatch its flames burn in; on a span, `to`
## the far end and `drop` the pole under each end.
static func _decoration(d: Dictionary) -> Variant:
	if typeof(d.get("wall")) != TYPE_INT or typeof(d.get("style")) != TYPE_INT or typeof(d.get("seed")) != TYPE_INT or typeof(d.get("lantern")) != TYPE_INT:
		return null
	if d.style < 0 or d.style >= DecorationLayout.STYLES.size() or not d.get("mount") in DecorationLayout.MOUNTS or (d.wall < 0) != (d.mount in ["ground", "span"]):
		return null
	if not DecorationLayout.stands(d.style, d.mount) or d.lantern < 0 or d.lantern >= Palette.count(Palette.Element.LANTERN):
		return null
	if not _finite(d.get("at")):
		return null
	for key in ["turn", "s", "side"]:
		if typeof(d.get(key)) != TYPE_FLOAT or not is_finite(d[key]):
			return null
	if d.s < 0.0 or d.s >= 4000.0 or absf(d.side) != 1.0:
		return null
	var out := {"wall": d.wall, "mount": d.mount, "style": d.style, "seed": d.seed, "at": d.at, "turn": d.turn, "s": d.s, "side": d.side, "lantern": d.lantern}
	if d.mount != "span":
		return out if not d.has("to") and not d.has("drop") else null
	if not _finite(d.get("to")) or typeof(d.get("drop")) != TYPE_VECTOR2 or not d.drop.is_finite():
		return null
	var span: Vector3 = d.to - d.at
	var run := Vector2(span.x, span.z).length()
	if run < DecorationLayout.SPAN_LEAST or run > DecorationLayout.SPAN_MOST or absf(span.y) > run * DecorationLayout.SPAN_STEEPEST:
		return null
	if not (d.drop.x >= 0.0 and d.drop.x <= DecorationLayout.POLE and d.drop.y >= 0.0 and d.drop.y <= DecorationLayout.POLE):
		return null
	out.to = d.to
	out.drop = d.drop
	return out


## `at` the ground point under its centre; `sink` how far it is pushed into the ground.
static func _boulder(d: Dictionary) -> Variant:
	var at: Variant = d.get("at")
	var turn: Variant = d.get("turn")
	var scale: Variant = d.get("scale")
	var sink: Variant = d.get("sink")
	if typeof(sink) != TYPE_FLOAT or not (sink >= 0.0 and sink < INF):
		return null
	if not _finite(at) or typeof(d.get("seed")) != TYPE_INT or not Palette.valid(d.get("paint")):
		return null
	if typeof(turn) != TYPE_QUATERNION or not turn.is_finite() or absf(turn.length() - 1.0) > 1e-3:
		return null
	if typeof(scale) != TYPE_FLOAT or not (scale >= BoulderLayout.LEAST and scale <= BoulderLayout.MOST) or not _stone_style(d.get("style")):
		return null
	return {"at": at, "turn": turn.normalized(), "sink": sink, "seed": d.seed, "scale": scale, "paint": d.paint, "style": d.style}


## Only the host's carries strokes and palette: an easel coming back as a taking is undone or a garden is rebuilt.
static func _easel(cmd: Dictionary, state: Dictionary, from_host: bool, out: Dictionary) -> bool:
	if not _stands(cmd) or not from_host and not Easels.room_at(cmd.at, state.easels):
		return false
	out.at = cmd.at
	out.yaw = cmd.yaw
	out.strokes = _strokes(cmd.get("strokes", []))
	out.palette = _strokes(cmd.get("palette", []))
	return out.strokes != null and out.palette != null and (from_host or (out.strokes.is_empty() and out.palette.is_empty()))


static func _stands(d: Dictionary) -> bool:
	var at: Variant = d.get("at")
	var yaw: Variant = d.get("yaw")
	return _finite(at) and typeof(yaw) == TYPE_FLOAT and is_finite(yaw) and absf(yaw) <= TAU


## `palette` true paints the oil palette's board, else the canvas.
static func _surface(cmd: Dictionary, state: Dictionary, out: Dictionary) -> bool:
	var e: Variant = cmd.get("easel")
	var palette: Variant = cmd.get("palette", false)
	out.easel = e
	out.palette = palette
	return typeof(e) == TYPE_INT and state.easels.has(e) and typeof(palette) == TYPE_BOOL


static func surface(cmd: Dictionary) -> String:
	return "palette" if cmd.palette else "strokes"


static func _strokes(d: Variant) -> Variant:
	if not d is Array or d.size() > Brushwork.MAX_STROKES:
		return null
	var out := []
	var samples := 0
	for s: Variant in d:
		var kept: Variant = Brushwork.clean(s)
		if kept == null:
			return null
		# Counting a stroke's dabs costs a pass over its samples, so a sheet past what a surface holds stops here.
		samples += Brushwork.count(kept)
		if samples > Brushwork.MAX_TOTAL:
			return null
		out.append(kept)
	return out if Brushwork.holds(out) else null


## Each command is checked against the garden as it stands, so no two may change the same thing; a player's batch
## holds at most one `show` and drops a command that no longer applies; every one of the host's must apply.
static func _batch(cmd: Dictionary, state: Dictionary, from_host: bool, out: Dictionary, ground: Terrain) -> bool:
	var cmds: Variant = cmd.get("cmds")
	# The host's batches include undoing a build taken with all that stood on it, however much that was.
	var most := MAX_SNAPSHOT if from_host else MAX_BATCH
	if not cmds is Array or cmds.is_empty() or cmds.size() > most:
		return false
	var allowed := BATCHED + (PUTS.values() + HOST_BATCHED if from_host else [])
	var seen := {}
	out.cmds = []
	for c: Variant in cmds:
		if not c is Dictionary or not c.get("op") in allowed:
			return false
		var one: Dictionary = c.duplicate()
		one.erase("token")
		if from_host:
			one.seq = cmd.seq
			one.by = cmd.by
		var kept := clean(one, state, from_host, ground)
		if kept.is_empty():
			if from_host:
				return false
			continue
		for k in ["seq", "by"]:
			kept.erase(k)
		# The host's undo of a drowning shows plants again beside what it undoes, which may itself show some.
		var ids: Array = Array(kept.ids) if kept.has("ids") else ([kept.id] if kept.has("id") else ([] if from_host and kept.op == "show" else [-1]))
		for id: int in ids:
			var key := "%s%d" % ["w" if kept.op == "wall" or kept.get("of") == "walls" else ("e" if kept.op == "easel" or kept.get("of") == "easels" else ("q" if id >= 0 else kept.op)), id]
			if seen.has(key):
				return false
			seen[key] = true
		out.cmds.append(kept)
	return not out.cmds.is_empty() and seen.size() <= most


static func _finite(v: Variant) -> bool:
	return typeof(v) == TYPE_VECTOR3 and v.is_finite() and Terrain.ROOM.has_point(v)


static func _on_roof(c: Vector2) -> bool:
	return c.is_finite() and absf(c.x) < MAX_LENGTH * 0.5 and absf(c.y) < MAX_LENGTH * 0.5


static func _in(x: Variant, range: Vector2) -> bool:
	return typeof(x) == TYPE_FLOAT and x >= range.x and x <= range.y


static func _at_least(x: Variant, low: float) -> bool:
	return typeof(x) == TYPE_FLOAT and is_finite(x) and x >= low


static func _stroke(points: Variant) -> bool:
	return typeof(points) == TYPE_PACKED_VECTOR3_ARRAY and points.size() >= 2 and points.size() <= MAX_POINTS and Array(points).all(_finite) and length(points) <= MAX_LENGTH


static func _wall(d: Variant) -> Variant:
	if not d is Dictionary:
		return null
	var points: Variant = d.get("points")
	if not _stroke(points):
		return null
	if not _at_least(d.get("height"), WallLayout.MIN_HEIGHT) or typeof(d.get("seed")) != TYPE_INT or typeof(d.get("closed")) != TYPE_BOOL:
		return null
	var rise: Variant = d.get("rise")
	if not _at_least(rise, 0.0) or (rise > 0.0 and not d.closed):
		return null
	var top: Variant = d.get("top")
	if typeof(top) != TYPE_INT or top < 0 or top >= WallLayout.Top.size():
		return null
	if typeof(d.get("fence")) != TYPE_BOOL:
		return null
	var finish: Variant = d.get("finish")
	if typeof(finish) != TYPE_INT or finish < 0 or finish >= WallLayout.Finish.size() or not WallLayout.suits(finish, d.fence):
		return null
	var wear: Variant = d.get("wear")
	if not _in(wear, Vector2(0.0, 1.0)) or (wear > 0.0 and finish != WallLayout.Finish.PLASTER):
		return null
	var foundation: Variant = d.get("foundation")
	if typeof(foundation) != TYPE_INT or not foundation in WallLayout.foundations(d):
		return null
	var planks: Variant = d.get("planks")
	if typeof(planks) != TYPE_BOOL:
		return null
	var gable_end: Variant = d.get("gable_end")
	if typeof(gable_end) != TYPE_INT or gable_end < 0 or gable_end >= WallLayout.GableEnd.size():
		return null
	var openings: Variant = d.get("openings")
	var lanterns: Variant = d.get("lanterns")
	var flags: Variant = d.get("flags")
	if typeof(openings) != TYPE_PACKED_VECTOR4_ARRAY or openings.size() > MAX_FITTINGS or not Array(openings).all(func(w: Vector4) -> bool: return w.is_finite() and w.x >= 0.0 and w.x < 4000.0 and w.y >= 0.0 and w.z == floorf(w.z) and w.z >= 0.0 and w.z < WallLayout.Family.size() and w.w >= WallLayout.MIN_SIZE):
		return null
	if typeof(lanterns) != TYPE_PACKED_VECTOR3_ARRAY or lanterns.size() > MAX_FITTINGS or not Array(lanterns).all(func(l: Vector3) -> bool: return l.is_finite() and l.x >= 0.0 and l.x < 4000.0 and l.y >= 0.0 and absf(l.z) == 1.0):
		return null
	if typeof(flags) != TYPE_PACKED_FLOAT32_ARRAY or flags.size() > MAX_FITTINGS or not Array(flags).all(func(f: float) -> bool: return is_finite(f) and f >= 0.0 and f < 4000.0):
		return null
	if d.fence and not (Array(openings).all(func(o): return o.z == WallLayout.Family.ARCHWAY and o.w == 1.0) and flags.is_empty()):
		return null
	var ruins: Variant = d.get("ruins")
	if typeof(ruins) != TYPE_PACKED_VECTOR2_ARRAY or ruins.size() > MAX_RUINS or not Array(ruins).all(func(r: Vector2) -> bool: return r.is_finite() and r.x >= 0.0 and r.y > r.x and r.y < 4000.0):
		return null
	if not ruins.is_empty() and (d.fence or d.has("roof")):
		return null
	var on: Variant = d.get("on")
	if not _supports(on):
		return null
	var paint: Variant = d.get("paint")
	if not Palette.valid(paint):
		return null
	var clutter: Variant = _clutter(d)
	if clutter == null or d.fence and not clutter.is_empty():
		return null
	var out := {"points": points, "height": d.height, "rise": rise, "seed": d.seed, "closed": d.closed, "top": top, "fence": d.fence, "openings": openings, "lanterns": lanterns, "flags": flags, "clutter": clutter, "ruins": ruins, "finish": finish, "wear": wear, "foundation": foundation, "planks": planks, "gable_end": gable_end, "on": on, "paint": paint}
	if d.has("roof"):
		var r: Variant = d.roof
		if not r is Dictionary or typeof(r.get("kind")) != TYPE_INT or r.kind < 0 or r.kind >= RoofLayout.Kind.size():
			return null
		if not _finite(r.get("center")) or not _at_least(r.get("radius"), MIN_ROOF_RADIUS) or typeof(r.get("seed")) != TYPE_INT:
			return null
		if not _at_least(r.get("pitch"), 0.0) or not _at_least(r.get("curve"), -RoofLayout.CURVE) or r.curve > RoofLayout.CURVE:
			return null
		var chimneys: Variant = r.get("chimneys")
		if typeof(chimneys) != TYPE_PACKED_VECTOR2_ARRAY or chimneys.size() > MAX_CHIMNEYS or not Array(chimneys).all(_on_roof) or typeof(r.get("flag")) != TYPE_BOOL:
			return null
		var dormers: Variant = r.get("dormers")
		if typeof(dormers) != TYPE_PACKED_VECTOR2_ARRAY or dormers.size() > MAX_DORMERS or not Array(dormers).all(_on_roof):
			return null
		if r.kind == RoofLayout.Kind.CONE and not dormers.is_empty():
			return null
		var hatches: Variant = r.get("hatches")
		if typeof(hatches) != TYPE_PACKED_VECTOR2_ARRAY or hatches.size() > MAX_HATCHES or not Array(hatches).all(_on_roof):
			return null
		if not _at_least(r.get("overhang"), 0.0) or r.overhang > RoofLayout.MAX_OVERHANG:
			return null
		if typeof(r.get("deck")) != TYPE_INT or r.deck < 0 or r.deck >= RoofLayout.Deck.size():
			return null
		if typeof(r.get("thatch")) != TYPE_BOOL:
			return null
		if r.kind == RoofLayout.Kind.CONE:
			out.finish = WallLayout.Finish.BARE
			out.wear = 0.0
		out.roof = {"kind": r.kind, "center": r.center, "radius": r.radius, "pitch": r.pitch, "curve": r.curve, "seed": r.seed, "chimneys": chimneys, "dormers": dormers, "hatches": hatches, "overhang": r.overhang, "deck": r.deck, "flag": r.flag, "thatch": r.thatch}
	return out


## `now` with `d` applied must pass as a whole build of garden table `of`.
static func _reshape(of: String, d: Dictionary, now: Dictionary) -> Variant:
	if d.is_empty():
		return null
	var out := {}
	for name in d:
		# `data.to = ` stores a StringName key; the garden keeps Strings.
		if typeof(name) != TYPE_STRING and typeof(name) != TYPE_STRING_NAME:
			return null
		var k := String(name)
		if k in RESHAPES[of]:
			out[k] = d[k]
		elif k == "roof" and now.has("roof") and d.roof is Dictionary and not d.roof.is_empty():
			out[k] = {}
			for field in d.roof:
				if typeof(field) != TYPE_STRING and typeof(field) != TYPE_STRING_NAME:
					return null
				var r := String(field)
				if not r in ["kind", "center", "radius", "pitch", "curve", "chimneys", "dormers", "hatches", "overhang", "deck", "flag", "thatch"]:
					return null
				out[k][r] = d.roof[r]
		elif k == "paint" and d.paint is Dictionary and not d.paint.is_empty():
			out[k] = {}
			for e in d.paint:
				if typeof(e) != TYPE_INT or not Palette.SWATCHES.has(e) or typeof(d.paint[e]) != TYPE_INT:
					return null
				out[k][e] = d.paint[e]
		else:
			return null
	var trial := World.reshaped(now, out)
	var cleaned: Variant = _whole(of, trial)
	if cleaned == null:
		return null
	if of == "walls":
		for k in ["finish", "wear"]:
			if cleaned[k] != trial[k]:
				out[k] = cleaned[k]
	return out


static func _whole(of: String, d: Dictionary) -> Variant:
	match of:
		"walls":
			return _wall(d)
		"stairs":
			return _stairs(d)
		"decorations":
			return _decoration(d)
		"easels":
			return d if _stands(d) else null
		"paths":
			return _path(d)
	return _boulder(d)


static func _path(d: Dictionary) -> Variant:
	if typeof(d.get("seed")) != TYPE_INT:
		return null
	var clutter: Variant = _clutter(d)
	if clutter == null:
		return null
	var surface: Variant = d.get("surface")
	if typeof(surface) != TYPE_INT or surface < 0 or surface >= PathLayout.Surface.size():
		return null
	var points: Variant = d.get("points")
	var halves: Variant = d.get("half_widths")
	if not _stroke(points):
		return null
	if typeof(halves) != TYPE_PACKED_FLOAT32_ARRAY or halves.size() != points.size() or not Array(halves).all(func(h: float) -> bool: return h >= PathLayout.HALF_WIDTH.x - 0.001 and h <= PathLayout.HALF_WIDTH.y + 0.001):
		return null
	return {"points": points, "half_widths": halves, "seed": d.seed, "surface": surface, "clutter": clutter}


static func _clutter(d: Dictionary) -> Variant:
	var list: Variant = d.get("clutter", PackedVector4Array())
	if typeof(list) != TYPE_PACKED_VECTOR4_ARRAY or list.size() > ClutterLayout.MOST or not Array(list).all(ClutterLayout.valid):
		return null
	return list


static func _ground(cmd: Dictionary, out: Dictionary) -> bool:
	var kind: Variant = cmd.get("kind")
	var stamps: Variant = cmd.get("stamps")
	if typeof(kind) != TYPE_INT or not kind in [Ground.Kind.MEADOW, Ground.Kind.STONE]:
		return false
	if typeof(stamps) != TYPE_PACKED_VECTOR4_ARRAY or stamps.is_empty() or stamps.size() > MAX_STAMPS:
		return false
	var radius := Vector2(FloraTool.MIN_RADIUS * FloraTool.STAMP_CORE, FloraTool.MAX_RADIUS * FloraTool.STAMP_CORE)
	var verge := FloraTool.STAMP_VERGE / FloraTool.STAMP_CORE
	for s: Vector4 in stamps:
		if not (s.is_finite() and _finite(Vector3(s.x, 0, s.y)) and s.z >= radius.x - 0.001 and s.z <= radius.y + 0.001 and s.w >= radius.x * verge - 0.001 and s.w <= radius.y * verge + 0.001):
			return false
	out.kind = kind
	out.stamps = stamps
	if kind == Ground.Kind.STONE:
		out.style = cmd.get("style")
		return _stone_style(out.style)
	return true


static func _stone_style(style: Variant) -> bool:
	return typeof(style) == TYPE_INT and style >= 0 and style < StoneStyles.STYLES.size()


static func _plant(cmd: Dictionary, out: Dictionary, from_host: bool) -> bool:
	if typeof(cmd.get("seed")) != TYPE_INT:
		return false
	out.seed = cmd.seed
	out.kind = cmd.get("kind")
	if typeof(out.kind) != TYPE_STRING:
		return false
	if out.kind in Flora.PLACED:
		out.at = cmd.get("at")
		return _finite(out.at)
	var dabs: Variant = cmd.get("dabs")
	if not out.kind in Flora.BRUSHES or not dabs is Array or dabs.is_empty() or dabs.size() > MAX_DABS:
		return false
	var total := 0
	for d: Variant in dabs:
		if not d is Array or d.size() != 3 or not _finite(d[0]) or not _in(d[1], Vector2(FloraTool.MIN_RADIUS, FloraTool.MAX_RADIUS)) or typeof(d[2]) != TYPE_INT or d[2] < 1 or d[2] > MAX_STROKE:
			return false
		total += d[2]
		if total > MAX_STROKE:
			return false
	out.dabs = dabs.map(func(d: Array) -> Array: return [d[0], d[1], d[2]])
	if cmd.has("skip") and from_host:
		var skip: Variant = cmd.skip
		if typeof(skip) != TYPE_PACKED_INT32_ARRAY or skip.size() > total or not Array(skip).all(func(i: int) -> bool: return i >= 0 and i < total):
			return false
		out.skip = skip
	return true


static func _show(plants: Dictionary, state: Dictionary, out: Dictionary) -> bool:
	out.plants = {}
	for g: Variant in plants:
		var at: Variant = plants[g]
		if typeof(g) != TYPE_INT or not state.groups.has(g) or typeof(at) != TYPE_PACKED_INT32_ARRAY:
			return false
		var size: int = state.groups[g].size
		if at.size() > size or not Array(at).all(func(i: int) -> bool: return i >= 0 and i < size):
			return false
		out.plants[g] = at
	return true


## `turn` is about its foot, from how it grew. A planted tree or bush is its group's first plant; the meadow group
## lists its own in `trees` and `bushes`. Only a tree takes species, scale and moss.
static func _tree(cmd: Dictionary, state: Dictionary, out: Dictionary) -> bool:
	var g: Variant = cmd.get("group")
	var i: Variant = cmd.get("index")
	if typeof(g) != TYPE_INT or typeof(i) != TYPE_INT or not state.groups.has(g):
		return false
	var group: Dictionary = state.groups[g]
	var tree: bool = i == 0 if group.kind == "tree" else group.get("trees", PackedInt32Array()).has(i)
	var bush: bool = i == 0 if group.kind == "bush" else group.get("bushes", PackedInt32Array()).has(i)
	if not tree and (not bush or cmd.has("species") or cmd.has("scale") or cmd.has("moss")):
		return false
	if cmd.has("at"):
		if not _finite(cmd.at):
			return false
		out.at = cmd.at
	if cmd.has("turn"):
		if typeof(cmd.turn) != TYPE_FLOAT or not is_finite(cmd.turn):
			return false
		out.turn = wrapf(cmd.turn, -PI, PI)
	if cmd.has("species"):
		var species: Variant = cmd.species
		if typeof(species) != TYPE_INT or species < 0 or species >= FloraLayout.Species.size():
			return false
		out.species = species
	if cmd.has("scale"):
		var scale: Variant = cmd.scale
		if typeof(scale) != TYPE_FLOAT or not (scale >= FloraLayout.SCALES.x and scale <= FloraLayout.SCALES.y):
			return false
		out.scale = scale
	if cmd.has("moss"):
		if typeof(cmd.moss) != TYPE_BOOL:
			return false
		out.moss = cmd.moss
	out.group = g
	out.index = i
	return out.has("at") or out.has("turn") or out.has("species") or out.has("scale") or out.has("moss")


static func _heights(cmd: Dictionary, out: Dictionary) -> bool:
	var cells: Variant = cmd.get("cells")
	var values: Variant = cmd.get("values")
	if typeof(cells) != TYPE_RECT2I or typeof(values) != TYPE_PACKED_FLOAT32_ARRAY:
		return false
	if cells.size.x < 1 or cells.size.y < 1 or not Terrain.ALL.encloses(cells) or values.size() != cells.get_area():
		return false
	for v in values:
		if not absf(v) <= Terrain.RELIEF:
			return false
	out.cells = cells
	out.values = values
	return true


## `put`: level by the grid point each pond fills from. Only the host's commands, which undo or rebuild, carry ponds,
## but for a player's one pond put by the pond tool. `drop`: the grid points of ponds taken out.
static func _ponds(cmd: Dictionary, state: Dictionary, from_host: bool, out: Dictionary) -> bool:
	var put: Variant = cmd.get("put", {})
	var drop: Variant = cmd.get("drop", [])
	if not put is Dictionary or not drop is Array or put.size() > MAX_PONDS or drop.size() > MAX_PONDS:
		return false
	if not from_host and (not drop.is_empty() or put.size() > int(cmd.op == "ponds")):
		return false
	for g: Variant in put:
		var level: Variant = put[g]
		if typeof(g) != TYPE_VECTOR2I or not Terrain.ALL.has_point(g) or typeof(level) != TYPE_FLOAT or not is_finite(level):
			return false
	for g: Variant in drop:
		if typeof(g) != TYPE_VECTOR2I or not state.ponds.has(g) or put.has(g):
			return false
	if not put.is_empty():
		out.put = put.duplicate()
	if not drop.is_empty():
		out.drop = drop.duplicate()
	return true


static func _pointed(put: Dictionary, state: Dictionary, ground: Terrain) -> bool:
	var g: Vector2i = put.keys()[0]
	return (state.ponds.has(g) or state.ponds.size() < MAX_PONDS) and Water.fill(ground, g, put[g]) != null


static func _stairs(d: Dictionary) -> Variant:
	for key in ["a", "b"]:
		if not _finite(d.get(key)):
			return null
	var length: float = d.a.distance_to(d.b)
	if length < STAIRS_SHORTEST or length > MAX_LENGTH or not _in(d.get("width"), StairLayout.WIDTH) or not _in(d.get("sag"), Vector2(0.0, StairLayout.SAG_MOST)) or not StairLayout.sag_fits(d.a, d.b, d.sag):
		return null
	if typeof(d.get("seed")) != TYPE_INT or not d.get("rail") in StairLayout.RAILS or not Palette.valid(d.get("paint")):
		return null
	var on: Variant = d.get("on")
	if not _supports(on):
		return null
	var carts: Variant = d.get("carts")
	if typeof(carts) != TYPE_INT or carts < 0 or carts > CartTrack.MOST or carts > 0 and not StairLayout.decked(d) or not _in(d.get("train_at"), Vector2(0.0, 1.0)):
		return null
	return {"a": d.a, "b": d.b, "width": d.width, "sag": d.sag, "seed": d.seed, "rail": d.rail, "paint": d.paint, "on": on, "carts": carts, "train_at": d.train_at}
