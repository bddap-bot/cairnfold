class_name Herds
extends Grazers

## Sheep grazing beside the player's fences.

const CAP := 8
const FLOCK := Vector2i(2, 4)
const MIN_FENCE := 6.0
const BAND := Vector2(1.0, 7.0)
const END := 0.5
## Beyond its first grass; further if nearer is in sight or has no clear way.
const WALK_FROM := 12.0
const SPEED := {State.ENTER: 0.5, State.WALK: 0.45, State.FLEE: 1.5, State.LEAVE: 0.55, State.GRAZE: 0.12}
const LIE_FOR := Vector2(20.0, 45.0)
const SCARE := 1.0
static var appetite := Wildlife.Appetite.new(Wildlife.Eat.UNDER_HAND, 4.0, 0.9, 0.55, Vector2(6.0, 12.0), Vector2(10.0, 25.0), 0.4)
const BLEAT_EVERY_SECONDS := 75.0
## Metres past its fleece a calm hand counts as touching it.
const TOUCH := 0.05
## Seconds stroked before, once the hand lifts, it follows.
const PET_FOR := 1.0
## Seconds a lifted hand is waited for before it follows or goes on.
const PET_WAIT := 1.2
## Radians it leans into the hand.
const LEAN := 0.14
## Metres short of the player it stops.
const FOLLOW_GAP := 1.1
## Seconds it follows, which at its walk is a few metres.
const FOLLOW_FOR := 7.0

## As of the last `look`.
var pastures: Array[Wall] = []


class Flock extends Band:
	var fence: Wall
	## +1 or -1 along the fence's tangent × UP, its right-hand normal.
	var side := 1.0


func _init(home: Wildlife, seed: int) -> void:
	super(home, seed)
	lie_chance = 0.12


func empty_pastures() -> Array:
	return pastures.filter(func(w: Wall) -> bool: return bands.all(func(f: Flock) -> bool: return _leaving(f) or f.fence != w))


func tick(delta: float) -> void:
	for i in range(pastures.size() - 1, -1, -1):
		if not is_instance_valid(pastures[i]) or pastures[i].gone:
			pastures.remove_at(i)
	super(delta)


func _keep(b: Band, _delta: float) -> void:
	if not _grazing(b):
		_leave(b)


func look() -> void:
	pastures.clear()
	var walls := wildlife.walls
	if walls != null:
		for w in walls.walls:
			if is_instance_valid(w) and w.finished and w.layout.fence and standing_length(w.layout) >= MIN_FENCE:
				pastures.append(w)
	for b in bands:
		if not _leaving(b) and not _grazing(b):
			_leave(b)
	super()


static func standing_length(layout: WallLayout) -> float:
	var out := layout.length()
	for r in layout.ruins:
		out -= r.y - r.x
	return out


func arrive(fence: Wall) -> void:
	var f := Flock.new()
	f.fence = fence
	f.side = 1.0 if rng.randf() < 0.5 else -1.0
	var first: Variant = _spot(f, null)
	if first == null:
		f.side = -f.side
		first = _spot(f, null)
	var n := mini(rng.randi_range(FLOCK.x, FLOCK.y), CAP - all().size())
	if first == null or n <= 0:
		return
	_walk_in(f, first, n, WALK_FROM, 1.1, func() -> Sheep:
		return Sheep.new(rng.randf() * 10.0, rng.randf_range(Sheep.SIZE.x, Sheep.SIZE.y), Color.WHITE.lerp(Sheep.TINTS[rng.randi() % Sheep.TINTS.size()], rng.randf())))


func _speed(_a: Node3D, state: State) -> float:
	return SPEED[state]


func _appetite(_a: Node3D) -> Wildlife.Appetite:
	return appetite


func _alarm(b: Band, a: Node3D, _delta: float) -> void:
	var fright: Node3D = wildlife._startled(a.position + Vector3.UP * 0.55 * a.size, SCARE)
	if fright != null:
		_flee(b, a, fright.global_position)


## The calm hand touching `a`'s fleece, or null; one holding seeds out is feeding it, not petting it.
func _petting(a: Sheep) -> Hand:
	for h in wildlife.hands:
		if h is Hand and h.is_inside_tree() and h.tracked() and not h.holds_seeds() and not wildlife.sudden(h):
			var p := h.global_transform * HandStop.CENTRE
			if p.distance_to(a.global_position) < 1.2 * a.size and a.touches(p, TOUCH):
				return h as Hand
	return null


func _think(b: Band, a: Node3D, delta: float) -> void:
	super(b, a, delta)
	if a.state in [State.GRAZE, State.STAND, State.WALK, State.FOLLOW] and _petting(a as Sheep) != null:
		a.state = State.PET
		a.timer = PET_WAIT
		a.petted = 0.0
		a.goal = a.position
	if a.state != State.PET:
		a.lean_to(Vector2.ZERO, delta)


func _settled_tick(a: Node3D, delta: float) -> void:
	wildlife.calls.now_and_then("bleat", a.position, BLEAT_EVERY_SECONDS, delta)


func _other(_b: Band, a: Node3D, delta: float) -> void:
	match a.state:
		State.LIE:
			a.pose(Motion.LIE, delta)
			a.timer -= delta
			if a.timer <= 0.0:
				_stand(a)
		State.PET:
			_stroked(a as Sheep, delta)
		State.FOLLOW:
			_after_player(a as Sheep, delta)


## Stroked, it stands and leans toward the hand; the hand lifted a while, it follows the player if stroked long enough.
func _stroked(a: Sheep, delta: float) -> void:
	a.pose(Motion.IDLE, delta)
	var h := _petting(a)
	if h == null:
		a.lean_to(Vector2.ZERO, delta)
		a.timer -= delta
		if a.timer > 0.0:
			return
		if a.petted >= PET_FOR:
			a.state = State.FOLLOW
			a.timer = FOLLOW_FOR
			a.goal = a.position
		else:
			_stand(a)
		return
	a.timer = PET_WAIT
	a.petted += delta
	var at := a.global_transform.affine_inverse() * (h.global_transform * HandStop.CENTRE)
	a.lean_to(Vector2(at.x, at.z).limit_length(0.15) / 0.15 * LEAN, delta)


## A little way after the player, stopping short of them, then it stands.
func _after_player(a: Sheep, delta: float) -> void:
	a.timer -= delta
	var me: Node3D = wildlife.viewer
	if me == null or a.timer <= 0.0:
		_stand(a)
		return
	var at := me.global_position
	var to := Vector3(at.x - a.position.x, 0, at.z - a.position.z)
	if to.length() > FOLLOW_GAP + 0.05:
		var spot := at - to.normalized() * FOLLOW_GAP
		if Vector2(spot.x - a.goal.x, spot.z - a.goal.z).length() > 0.25:
			if not _walkable(a, spot):
				_stand(a)
				return
			a.goal = wildlife.terrain.ground(spot.x, spot.z)
	if _off_goal(a):
		_go(a, a.goal, _speed(a, State.WALK), delta)
	else:
		a.pose(Motion.IDLE, delta)
		Wildlife._face(a, to, delta * TURN)


func _lie(a: Node3D) -> void:
	a.state = State.LIE
	a.timer = rng.randf_range(LIE_FOR.x, LIE_FOR.y)


func _grazing(f: Flock) -> bool:
	return is_instance_valid(f.fence) and not f.fence.gone and pastures.has(f.fence)


func _anywhere(b: Band) -> Vector3:
	var f := b as Flock
	var layout := f.fence.layout
	var total := layout.length()
	var at := layout.frame_at(rng.randf_range(END, maxf(total - END, END)))
	var normal: Vector3 = (at.tangent as Vector3).cross(Vector3.UP) * f.side
	return at.point + normal * rng.randf_range(BAND.x, BAND.y)


func _within(b: Band, p: Vector3) -> bool:
	var f := b as Flock
	var layout := f.fence.layout
	var s := layout.closest_s(p)
	if s < END or s > layout.length() - END:
		return false
	var at := layout.frame_at(s)
	var off := Vector3(p.x - at.point.x, 0, p.z - at.point.z)
	var d := off.length()
	return d >= BAND.x and d <= BAND.y and off.dot((at.tangent as Vector3).cross(Vector3.UP)) * f.side > 0.0
