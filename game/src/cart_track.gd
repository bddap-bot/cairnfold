class_name CartTrack
extends RefCounted

## The line a train rides: the lines of flights, landings and bridges (`StairLayout.line`) whose ends meet, end to end.

## Metres: ends of two stairs' lines this near join, so two flights whose feet meet, each line running a tread past
## its foot, join too.
const JOIN := 1.0
## Carts in a train.
const MOST := 6
## Of the cosine between the way back into the track and the way into a line meeting it: a line that turns back more
## sharply than this does not join, so two flights side by side make no hairpin.
const TURN := 0.5
## Metres between the middles of coupled carts.
const PITCH := 1.4
## Metres a second, either way.
const FASTEST := 4.0
## Metres a second gained each second at a full stick; a train brakes as hard for an open track's end.
const THROTTLE := 1.5
## Metres a second: slower than this a train the stick leaves alone slows to a stop, so pulling it back brings the train
## to rest.
const CREEP := 0.3

var ids := PackedInt32Array()
var points := PackedVector3Array()
var length := 0.0
var closed := false
var _along := PackedFloat32Array()
## Per stair: [distance its line starts at, its length, whether the track runs it from its upper end].
var _spans := {}


## The track through stairs `id`, from `lines` (stairs id -> its line); null if no cart rides it.
static func through(lines: Dictionary, id: int) -> CartTrack:
	if lines.get(id, PackedVector3Array()).size() < 2:
		return null
	var keys := lines.keys()
	keys.sort()
	var chain: Array = [[id, false]]
	var used := {id: true}
	while true:
		var next := _joining(lines, keys, used, chain.back(), true)
		if next.is_empty():
			break
		chain.append(next)
		used[next[0]] = true
	var track := CartTrack.new()
	track.closed = chain.size() > 2 and _tip(lines, chain.back(), true)[0].distance_to(_tip(lines, chain[0], false)[0]) <= JOIN
	while not track.closed:
		var before := _joining(lines, keys, used, chain[0], false)
		if before.is_empty():
			break
		chain.push_front([before[0], not before[1]])
		used[before[0]] = true
	track._lay(lines, _settled(chain, track.closed))
	return track


## The chain one way whichever of its stairs it was found from, so a train stands the same through any of them: an open
## one from its end of the lower id, a loop from its lowest id, run up from its lower end.
static func _settled(chain: Array, closed: bool) -> Array:
	var first: int = chain.map(func(link: Array) -> int: return link[0]).min()
	if closed and chain.any(func(link: Array) -> bool: return link[0] == first and link[1]) or not closed and chain[0][0] > chain.back()[0]:
		chain.reverse()
		for link: Array in chain:
			link[1] = not link[1]
	if closed:
		var at := chain.find_custom(func(link: Array) -> bool: return link[0] == first)
		chain = chain.slice(at) + chain.slice(0, at)
	return chain


## [id, run from its upper end] of the unused line with an end nearest the `last` (else first) end of chain link
## `link` within JOIN that carries on from it rather than turning back (TURN), [] if none.
static func _joining(lines: Dictionary, keys: Array, used: Dictionary, link: Array, last: bool) -> Array:
	var tip := _tip(lines, link, last)
	var best := []
	var near := JOIN
	for k: int in keys:
		var line: PackedVector3Array = lines[k]
		if used.has(k) or line.size() < 2:
			continue
		for upper: bool in [false, true]:
			var d: float = tip[0].distance_to(line[-1 if upper else 0])
			var into: Vector3 = _tip(lines, [k, upper], false)[1]
			if d <= near and _flat(tip[1]).dot(_flat(into)) < TURN:
				near = d
				best = [k, upper]
	return best


## [the point at the `last` (else first) end of a chain link as the track runs it, the way from there into the link].
static func _tip(lines: Dictionary, link: Array, last: bool) -> Array:
	var line: PackedVector3Array = lines[link[0]]
	var i := 0 if last == link[1] else line.size() - 1
	var j := 1 if i == 0 else i - 1
	return [line[i], line[j] - line[i]]


static func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z).normalized()


## Where two lines meet a little apart, the track neither runs back nor jumps: past the next line's start along the
## last, it stops there; short of it, it skips what of the next line lies behind it.
func _lay(lines: Dictionary, chain: Array) -> void:
	var ends := []
	for link: Array in chain:
		var line: PackedVector3Array = lines[link[0]].duplicate()
		if link[1]:
			line.reverse()
		var first := 0
		if points.size() >= 2:
			var stop := Geometry3D.get_closest_point_to_segment(line[0], points[-2], points[-1])
			if stop.distance_to(line[0]) < 0.05:
				points[-1] = stop
			else:
				while first < line.size() - 1 and (line[first] - points[-1]).dot(line[first + 1] - line[first]) < 0.0:
					first += 1
		var start := maxi(points.size() - 1, 0)
		for i in range(first, line.size()):
			if points.is_empty() or points[-1].distance_to(line[i]) >= 0.01:
				points.append(line[i])
		ids.append(link[0])
		ends.append([link[0], start, points.size() - 1, link[1]])
	if closed:
		points.append(points[0])
	for i in points.size():
		length += points[i].distance_to(points[i - 1]) if i > 0 else 0.0
		_along.append(length)
	for e: Array in ends:
		_spans[e[0]] = [_along[e[1]], _along[e[2]] - _along[e[1]], e[3]]


func around(s: float) -> float:
	return fposmod(s, length) if closed else clampf(s, 0.0, length)


func at(s: float) -> Vector3:
	s = around(s)
	var i := clampi(_along.bsearch(s), 1, points.size() - 1)
	var span := _along[i] - _along[i - 1]
	return points[i - 1].lerp(points[i], (s - _along[i - 1]) / span if span > 0.0 else 0.0)


## How far along the track a point `t` of stairs `id`'s line lies, its lower end 0 and its upper 1.
func distance_of(id: int, t: float) -> float:
	var span: Array = _spans[id]
	return span[0] + (1.0 - t if span[2] else t) * span[1]


## [stairs id, t] where the track is `s` along, as `distance_of` reads them.
func locate(s: float) -> Array:
	s = around(s)
	for id in ids:
		var span: Array = _spans[id]
		if s <= span[0] + span[1] or id == ids[-1]:
			var t := clampf((s - span[0]) / span[1], 0.0, 1.0) if span[1] > 0.0 else 0.0
			return [id, 1.0 - t if span[2] else t]
	return []


## Where the middle of a train of `carts` may stand: on an open track the whole train fits between its ends.
func middle_range(carts: int) -> Vector2:
	if closed:
		return Vector2(-INF, INF)
	var half := minf((carts - 1) * PITCH * 0.5, length * 0.5)
	return Vector2(half, length - half)


## How far along the track cart `i` of `carts` stands with the train's middle at `middle`: cart 0 the farthest along.
static func cart_at(middle: float, i: int, carts: int) -> float:
	return middle + ((carts - 1) * 0.5 - i) * PITCH


## Each cart's place, a PITCH apart about `middle`, faced and pitched along the track between its wheels. A train stands
## alike whichever way its track runs.
func train(middle: float, carts: int) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for i in carts:
		var s := cart_at(middle, i, carts)
		out.append(Transform3D(Basis.looking_at(ahead(s), Vector3.UP), at(s)))
	return out


## The way the track runs at `s`, over a cart's wheelbase.
func ahead(s: float) -> Vector3:
	var way := at(s + PITCH * 0.35) - at(s - PITCH * 0.35)
	return way.normalized() if way.length_squared() > 1e-6 and absf(way.normalized().y) < 0.99 else Vector3.FORWARD


## [middle, pace] after `delta` seconds with the stick pushed `push` of the way forward (negative back): a push speeds
## the train its way or slows it, through a stop to the other way; left alone it keeps its pace, slowing to a stop under
## CREEP; and an open track's ends brake it to rest. It never gains or loses more than THROTTLE a second.
func ride(middle: float, pace: float, push: float, carts: int, delta: float) -> Vector2:
	if absf(push) > Rig.DEADZONE:
		pace += push * THROTTLE * delta
	elif absf(pace) < CREEP:
		pace = move_toward(pace, 0.0, THROTTLE * delta)
	pace = clampf(pace, -FASTEST, FASTEST)
	var ends := middle_range(carts)
	if not closed:
		var room := ends.y - middle if pace > 0.0 else middle - ends.x
		pace = signf(pace) * minf(absf(pace), sqrt(2.0 * THROTTLE * maxf(room, 0.0)))
	middle += pace * delta
	return Vector2(fposmod(middle, length) if closed else clampf(middle, ends.x, ends.y), pace)
