class_name Quality
extends Node

## A knob is on the ladder only with a saving measured on a headset (docs/design.md "Automatic quality").

## `scale_3d` is a share of the swapchain's resolution; `share`: the rung's cost over the next one down, as a share of
## the frame, until measured. `files`: other people drawn in their own avatar files rather than a built-in body.
class Step:
	var grass_m: float
	var flowers_m: float
	var blob_detail: int
	var stone_near_m: float
	var ivy_m: float
	var shadows: bool
	var scale_3d: float
	var files: bool
	var rooms: bool
	var render_scale: float
	var msaa: Viewport.MSAA
	var reflections: bool
	var foveation: int
	var soft_shadows: bool
	var share: float

	func _init(flora: Array, drawn: Dictionary) -> void:
		grass_m = flora[0]
		flowers_m = flora[1]
		blob_detail = flora[2]
		stone_near_m = flora[3]
		ivy_m = flora[4]
		shadows = flora[5] if flora.size() > 5 else true
		scale_3d = flora[6] if flora.size() > 6 else 1.0
		files = flora[7] if flora.size() > 7 else true
		rooms = flora[8] if flora.size() > 8 else true
		render_scale = drawn.render_scale
		msaa = drawn.msaa
		reflections = drawn.reflections
		foveation = drawn.foveation
		soft_shadows = drawn.soft_shadows
		share = drawn.share


## Least loss per saving first, measured on the Quest 2 (docs/design.md "Which knobs matter" and "Anti-aliasing on the
## Quest 2"): reflections 0.7 to 1.9 ms, fixed foveation 0.7 to 1.2 ms, 4x to 2x MSAA 1.5 to 2.7 ms; the swapchain's
## share is its pixels'. The sun's soft shadow edges are nine compares for four (docs/shadows.md).
const DRAWN := [
	{"render_scale": 1.0, "msaa": Viewport.MSAA_4X, "reflections": true, "foveation": 0, "soft_shadows": true, "share": 0.37},
	{"render_scale": 1.0, "msaa": Viewport.MSAA_4X, "reflections": false, "foveation": 0, "soft_shadows": false, "share": 0.17},
	{"render_scale": 1.0, "msaa": Viewport.MSAA_4X, "reflections": false, "foveation": 3, "soft_shadows": false, "share": 0.31},
	{"render_scale": 1.0, "msaa": Viewport.MSAA_2X, "reflections": false, "foveation": 3, "soft_shadows": false, "share": 0.38},
	{"render_scale": 0.85, "msaa": Viewport.MSAA_2X, "reflections": false, "foveation": 3, "soft_shadows": false, "share": 0.47},
	{"render_scale": 0.7, "msaa": Viewport.MSAA_2X, "reflections": false, "foveation": 3, "soft_shadows": false, "share": 0.0},
]
## The share of 4x over 2x MSAA where nothing foveates: 0.19 to 0.24 on a Steam Frame, bare meadow or a file in view.
const UNFOVEATED_MSAA_SHARE := 0.21
## Cuts below DRAWN's last rung, columns in `Step`'s field order, least loss per saving first. Flowers past 60 m are
## under two pixels there.
const FLORA := [
	[60.0, 60.0, 2, 16.0, 35.0],
	[48.0, 60.0, 2, 16.0, 35.0],
	[36.0, 60.0, 2, 16.0, 35.0],
	[30.0, 60.0, 2, 16.0, 35.0],
	[24.0, 60.0, 2, 16.0, 35.0],
	[24.0, 60.0, 2, 8.0, 25.0],
	[24.0, 20.0, 2, 8.0, 25.0],
	[24.0, 20.0, 1, 8.0, 25.0],
	[24.0, 20.0, 1, 4.0, 12.0],
	[24.0, 20.0, 1, 4.0, 12.0, false, 1.0, true],
	[24.0, 20.0, 1, 4.0, 12.0, false, 0.78, true],
	[24.0, 20.0, 1, 2.0, 12.0, false, 0.78, true, false],
	[24.0, 20.0, 1, 2.0, 12.0, false, 0.78, false, false],
]
## The cheapest way of drawing the view with every reach whole.
const START := 5
static var ladder: Array[Step] = rungs()
## The last step a file may take the ladder down to: every eye pixel and every reach of the garden is kept.
static var for_files := _for_files()


static func rungs() -> Array[Step]:
	var out: Array[Step] = []
	for d: Dictionary in DRAWN:
		out.append(Step.new(FLORA[0], d))
	for i in range(1, FLORA.size()):
		out.append(Step.new(FLORA[i], DRAWN[-1]))
	return out


static func _for_files() -> int:
	for i in range(1, ladder.size()):
		if ladder[i].render_scale < 1.0 or ladder[i].grass_m < ladder[0].grass_m:
			return i - 1
	return ladder.size() - 1


## Private render layers, one table so no two uses share a bit. What the ladder cuts draws on LADDER_LAYER for the
## headset's views, and whole on FULL_LAYER, which only a photo sees (PhotoTool).
const LADDER_LAYER := 1 << 16
const FULL_LAYER := 1 << 17
## Only cameras and mirrors see the player's own avatar: their eyes would see its head from inside.
const SELF_LAYER := 1 << 18
## What only the eyes see: the player's own avatar without its head (Avatar.layer_for_wearer), a camera's style dial.
const EYES_LAYER := 1 << 19
## The black that covers the eyes (Rig.cover), and all they draw while it holds.
const COVER_LAYER := 1 << 15
## Every body drawn for a person but the player's own: what a mirror reflects (MirrorTool).
const PEOPLE_LAYER := 1 << 14
## A mirror's own light, which lights only the people it reflects.
const MIRROR_LAYER := 1 << 13
## Past the 20 layers a node is ever put on, so only a camera holds it: that camera draws the garden white
## (sculpture.gdshaderinc).
const SCULPTURE_LAYER := 1 << 20
const VIEW_MASK := 0xFFFFF & ~FULL_LAYER & ~MIRROR_LAYER & ~EYES_LAYER & ~COVER_LAYER
const PHOTO_MASK := 0xFFFFF & ~LADDER_LAYER & ~MIRROR_LAYER & ~EYES_LAYER & ~COVER_LAYER
const MIRROR_MASK := PEOPLE_LAYER | SELF_LAYER | MIRROR_LAYER
## A step down takes its reach at once: receding at this rate held a full garden over budget for 4 s on the Quest 2.
const REACH_M_PER_S := 8.0
const WARMUP_S := 5.0
## Down at their own body, which fills the most of a wearer's view.
const OWN_PITCH := deg_to_rad(-60.0)
## Frames drawn at each `primed` rung while loading, so pipelines and buffers exist before play (scripts/engine.patch):
## unprimed, a 3D scale or MSAA level cost the Quest 2 a 110 to 180 ms frame mid-play.
const PRIME_FRAMES := 2
## Frames drawn unfoveated at a swapchain size new to the session: on the Quest 2 a foveated draw into a new eye swapchain
## wrote past the end of its image, a GPU page fault, which these frames drawn first held off. The engine keeps each
## size's swapchain for the session (scripts/engine.patch), so a later visit foveates at once. Priming waits them out, so
## each rung still primes foveated.
const FRESH_SWAPCHAIN_FRAMES := 4

signal rungs_primed

var governor: Governor
## What `Interior.lit` holds between photos, one for every Quality in the process as it is.
static var rooms := true
var map := Map.new()
var people := People.new()
## The figure whose file People measures, and the step and density map it is measured under.
var _watched: Avatar
var _watched_under := []
## The player's own body.
var own: Avatar
## Frames the figure being measured stood in view with something not drawn yet.
var _undrawn := 0
## The way of drawing a file People measures off the view, drawn alone in a world of its own, and the GPU time last read
## of it.
var _off_way: Avatar.Way
var _off_camera: Camera3D
## What that camera sees as it shows the file.
var _off_mask := 0
## Frames since it was last shown there, and whether that frame drew all of it.
var _off_since := 0
var _off_whole := false
## The dearest read there since.
var _off_most := Vector2.ZERO
var _off_view: SubViewport
var _off_avatar: Avatar
var _off_sun: DirectionalLight3D
var _off_ms := 0.0
## The size, anti-aliasing and shadows it is drawn under.
var _off_under := []
## By `_off_under`, what the view takes with nothing in it, and the readings one not yet known is being told from.
var _empty := {}
var _empty_frames := PackedVector2Array()
var _said := ""
const SAY_SECONDS := 10.0
var _say_s := 0.0
## The falls of the ladder all back since a record last took them.
var spells: Array[Spell] = []
## A step held for measuring; -1 while governed. Each pin, and each release, starts the density map afresh and on, so
## two phases at one pinned step measure one map whatever the governed play before them did.
var pin := -1:
	set(n):
		pin = clampi(n, -1, ladder.size() - 1)
		map = Map.new()
		_applied = -1
var _pace: Callable
var budget_ms := 0.0
var frame_ms := 0.0
var fresh := false
var _viewport_ms := 0.0
var _xr: OpenXRInterface
## The main thread's time on a CPU as the last frame counted it (Metrics.thread_ns).
var _ran := PackedInt64Array()
var _flora: Flora
var _masonry: Masonry
var _look: Look
var view: Viewport
var covered := func() -> bool: return false
## Eye-tracked runtimes foveate along the gaze at no visible cost, so only a fixed level is a knob.
var _foveates := false
var _unfoveated_frames := 0
## The render scales whose swapchain this session has drawn its unfoveated frames into.
var _drawn_scales := {}
var _warm := 0.0
## Microseconds: the engine's delta is capped, which hides a stall.
var clock := func() -> int: return Time.get_ticks_usec()
var _tick := 0
var _primed := 0
var _priming := PackedInt32Array()
## -1 to apply the view knobs again.
var _applied := -1
var _settled := false


func _init(pace: Callable, xr: OpenXRInterface, flora: Flora, masonry: Masonry = null, look: Look = null) -> void:
	_pace = pace
	_xr = xr
	_flora = flora
	_masonry = masonry
	_look = look
	budget_ms = _budget()
	_foveates = xr != null and xr.is_foveation_supported() and not xr.is_eye_gaze_interaction_supported()
	governor = Governor.new(ladder.size() - 1, popping(), START if budget_ms > 0.0 else 0, shares(_foveates), idle(_foveates))
	if budget_ms > 0.0:
		_priming = primed()
	if xr != null:
		# The runtime drops a foveation level set before its session begins.
		xr.session_begun.connect(func() -> void:
			_applied = -1
			_drawn_scales.clear()
			_unfoveated_frames = FRESH_SWAPCHAIN_FRAMES)


func _ready() -> void:
	view = get_viewport()
	_apply(ladder[step()], step())
	RenderingServer.viewport_set_measure_render_time(view.get_viewport_rid(), true)


## Levels whose step up switches a knob seen at once across the view or on everyone, which must not flicker.
static func popping() -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in _changed(func(a: Step, b: Step) -> bool: return a.shadows != b.shadows or a.scale_3d != b.scale_3d or a.render_scale != b.render_scale or a.msaa != b.msaa or a.files != b.files or a.rooms != b.rooms):
		out.append(i - 1)
	return out


## Foveation on or off is another framebuffer, which `Map` also switches.
static func primed() -> PackedInt32Array:
	var out := PackedInt32Array([0])
	out.append_array(_changed(func(a: Step, b: Step) -> bool: return a.render_scale != b.render_scale or a.msaa != b.msaa or a.reflections != b.reflections or a.shadows != b.shadows or a.scale_3d != b.scale_3d or (a.foveation > 0) != (b.foveation > 0) or a.rooms != b.rooms))
	out.append(START)
	return out


static func idle(foveates: bool) -> PackedInt32Array:
	if foveates:
		return PackedInt32Array()
	return _changed(func(a: Step, b: Step) -> bool: return a.foveation != b.foveation and a.render_scale == b.render_scale and a.msaa == b.msaa and a.reflections == b.reflections)


static func _changed(differ: Callable) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in range(1, ladder.size()):
		if differ.call(ladder[i - 1], ladder[i]):
			out.append(i)
	return out


static func shares(foveates: bool) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for step: Step in ladder:
		out.append(step.share)
	for i in idle(foveates):
		out[i - 1] = 0.0
		out[i] = UNFOVEATED_MSAA_SHARE
	return out


static func full_detail(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter(&"full_layer", FULL_LAYER)


static func reach(now: float, to: float, delta: float) -> float:
	return to if to < now else move_toward(now, to, REACH_M_PER_S * delta)


static func median(values: PackedFloat32Array) -> float:
	var sorted := values.duplicate()
	sorted.sort()
	return sorted[sorted.size() / 2]


## A runtime may report no rate for its first frames: until it does, the weakest headset's.
func _budget() -> float:
	if not _pace.is_valid():
		return 0.0
	var hz: float = _pace.call()
	return 1000.0 / (hz if hz > 0.0 else Budget.REFRESH_HZ)


func priming() -> bool:
	return _primed < _priming.size() * PRIME_FRAMES


func held() -> bool:
	return pin >= 0 or budget_ms == 0.0


func step() -> int:
	return pin if pin >= 0 else governor.level


func files() -> bool:
	return ladder[step()].files and (budget_ms == 0.0 or people.measured())


## Whether People.refused, of file `key`, is of figure `a`.
func refuses(a: Avatar, key: String, tried: bool) -> bool:
	return a.way != null and a.way.key == key and (not tried or a == _watched)


## Whether the figure People measures stands whole in the frame.
var standing := func() -> bool: return _whole_in_view(_watched)
## Whether the last frame drew all it was given.
var all_drawn := func() -> bool: return nothing_skipped(view.get_viewport_rid())


## Starts the measuring of figure `a`'s file where People.admit has just let it in to be measured, at the step and
## density map it is measured under.
func watch(a: Avatar) -> void:
	if people.trial != null and a.way != null and a.way.key == people.trial.key and _watched == null:
		_watched = a
		_watched_under = [step(), map.on]
		_undrawn = 0
		a.tree_exited.connect(func() -> void: _watched = null if _watched == a else _watched, CONNECT_ONE_SHOT)


## Whether the frame of `viewport` drew all it was given: a draw whose shader or pipeline is still compiling is
## skipped, and a frame that skipped one reads the GPU time of what it did not draw.
static func nothing_skipped(viewport: RID) -> bool:
	return skipped(viewport, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE) == 0 and skipped(viewport, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW) == 0


## Draws the last frame of `viewport` left out, -1 where it was not drawn.
static func skipped(viewport: RID, type: RenderingServer.ViewportRenderInfoType) -> int:
	return RenderingServer.viewport_get_render_info(viewport, type, RenderingServer.VIEWPORT_RENDER_INFO_SKIPPED_DRAWS_IN_FRAME)


## Whether figure `a` stands in the view from its eyes to its hips, which a figure near enough to talk to still does: one
## at its edge costs a fraction of what it does in view. Its pose places it, not its node, which another player's avatar
## keeps at the origin.
func _whole_in_view(a: Avatar) -> bool:
	var camera := view.get_camera_3d() if view != null else null
	if camera == null or not a.is_visible_in_tree():
		return false
	var eyes := a.global_transform * a.eyes.origin
	var half := a.eye_height / 4.0
	for c in 8:
		var corner := eyes + Vector3(half if c & 1 else -half, a.eye_height * 0.1 if c & 2 else -a.eye_height / 2.0, half if c & 4 else -half)
		if not camera.is_position_in_frustum(corner):
			return false
	return true


## The dearest of the first `upto` ways of drawing file `key`, read as `worn`, that the headroom lets in (`admit`) in place
## of figure `stands`, which costs `freed`; null for a built-in, `key` "", for a file no way of which is let in, and until its
## figure is built.
func way(key: String, worn: Avatar.Worn, stands: Avatar = null, upto := 4, freed := Vector2.ZERO) -> Avatar.Way:
	if key == "":
		return null
	var ways := Avatar.ways(worn, key)
	if people.taken_back(ways):
		return null
	for i in mini(upto, ways.size()):
		if admit(ways[i], freed, stands):
			if built(ways[i]):
				return ways[i]
			people.hold_back(ways[i].key)
			return null
	return null


## A way dearer than figure `a` is drawn of its file, read as `worn`, that the headroom now lets in, or null. The figure
## is drawn the new way where it stands, so the price of its way now is freed: the main thread's anywhere, the GPU's where
## it stands in view, and so in the frames the headroom is read from.
func dearer(a: Avatar, worn: Avatar.Worn) -> Avatar.Way:
	if a.way == null:
		return way(a.source, worn, a)
	var at := Avatar.ways(worn, a.source).find_custom(func(w: Avatar.Way) -> bool: return w.key == a.way.key)
	if at < 0:
		return null
	return way(a.source, worn, a, at, people.cost(a.way.key) * Vector2(float(_whole_in_view(a)), 1.0))


## The way to draw file `key`, read as `worn`, for its wearer in place of `now`, the body they wear: the dearest the headroom lets
## in, one not yet priced standing for its price until it is, so a file is worn the moment it is put on. Null for a
## built-in, and where no way is let in.
func own_way(worn: Avatar.Worn, key: String, now: Avatar = null) -> Avatar.Way:
	var ways: Array[Avatar.Way] = []
	if key != "" and ladder[step()].files:
		ways = Avatar.ways(worn, key, true)
	var drawn := now.way.key if now != null and now.way != null else ""
	var freed := Vector2.ZERO
	if drawn != "":
		freed = people.cost(drawn)
		if freed == Vector2.ZERO:
			freed.y = now.core_ms
	var out: Avatar.Way = null
	if people.taken_back(ways):
		ways.clear()
	for w in ways:
		if w.key == drawn and people.stays(drawn, budget_ms * Governor.LINE) or admit(w, freed) or not people.judged(w.key) or people.admit_priced(w.key, budget_ms * Governor.LINE, freed):
			out = w
			break
	people.kept_ms = people.cost(out.key).x if out != null else 0.0
	if people.trial != null and people.trial.shown and (out.key if out != null else "") != drawn:
		people.abandon("the wearer's own body changed under it")
	return out


## Whether `count` figures can be drawn `way` without holding up a frame; unpaced, one is built as it is drawn.
func built(way: Avatar.Way, count := 1) -> bool:
	return budget_ms == 0.0 or way.worn.ready(way, count)


## The share of the eyes' width at which the view a file is priced in frames a figure as large as `a` stands before them;
## the whole of it with none to go by.
func _width(a: Avatar) -> float:
	var camera := view.get_camera_3d() if view != null else null
	if a == null or camera == null or not a.is_inside_tree():
		return 1.0
	var middle := a.global_transform * a.eyes.origin - Vector3(0, a.eye_height * 0.2, 0)
	return a.eye_height * 0.3 / tan(_fov() / 2.0) / maxf(camera.global_position.distance_to(middle), 0.01)


## The eye's field of view, bottom to top, in radians.
func _fov() -> float:
	if _xr != null:
		# An XR camera's own fov is unused: the runtime's projection is the eye's.
		var eye := _xr.get_projection_for_view(0, 1.0, 0.05, 400.0)
		return deg_to_rad(Projection.get_fovy(eye.get_fov(), 1.0 / eye.get_aspect()))
	return deg_to_rad(view.get_camera_3d().fov if view.get_camera_3d() != null else 75.0)


## Whether a file may be drawn `way` (People.admit) in place of figure `stands`, which costs `freed`; unpaced, nothing is
## priced. A file in view that fits once the ladder steps down has it step.
func admit(way: Avatar.Way, freed := Vector2.ZERO, stands: Avatar = null) -> bool:
	if budget_ms == 0.0 or not files():
		return files()
	var was := people.trial
	people.step = step()
	people.recovering = pin < 0 and governor.recovering()
	people.gives = governor.freed(for_files) if pin < 0 and stands != null and _whole_in_view(stands) else 0.0
	var width := _width(stands)
	var whole := people.admit(way.key, budget_ms * Governor.LINE, freed, way.own, width)
	if people.wants > 0.0:
		var was_at := governor.level
		governor.give_way(people.wants, for_files)
		people.step = step()
		people.wants = 0.0
		if governor.level != was_at:
			print("quality: step %d to %d, for %s" % [was_at, governor.level, people.why])
	if people.trial != was and people.trial != null and people.trial.off_view():
		_off_way = way
	if whole:
		governor.let_in_file()
	var said := "quality: %s %s, %s" % [Avatar.said(way), "let in" if whole else "held out", people.why]
	if said != _said:
		print(said)
		_said = said
	return whole


func _process(delta: float) -> void:
	var rid := view.get_viewport_rid()
	var ran := Metrics.thread_ns() if budget_ms > 0.0 else PackedInt64Array()
	var work := 0.0
	if not ran.is_empty() and not _ran.is_empty():
		work = (ran[0] - _ran[0]) / 1e6
	else:
		# The draw phase holds the waits for the refresh and the GPU, so what the engine times of it stands for it.
		var split := Metrics.main_split(Performance.get_frame_times())
		work = split.physics + split.scripts + split.sync + RenderingServer.get_frame_setup_time_cpu() + RenderingServer.viewport_get_measured_render_time_cpu(rid)
	_ran = ran
	frame(RenderingServer.viewport_get_measured_render_time_gpu(rid), delta, work, skipped(rid, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE) >= 0)


## `ms`, the view's GPU time, and `work`, the main thread's without its waits. The timer may read nothing while a cold
## driver compiles, so what loading draws first is counted by `drawn`.
func frame(ms: float, delta: float, work := 0.0, drawn := true) -> void:
	var now: int = clock.call()
	var dt := (now - _tick) / 1000000.0 if _tick > 0 else delta
	_tick = now
	# The timer holds its last reading while the runtime skips rendering, as with the headset off the head.
	fresh = ms > 0.0 and ms != _viewport_ms
	_viewport_ms = ms
	# The viewport's timer leaves out the paint the canvases run on the GPU outside it.
	frame_ms = ms + Canvas.gpu_ms()
	if budget_ms > 0.0 and fresh:
		# The runtime may report the shell's rate for the first frames, so the budget follows it every frame.
		budget_ms = _budget()
		var stands := false
		var tried := false
		if _warm > WARMUP_S and not priming() and not covered.call():
			var measuring := people.trial
			if measuring != null and measuring.shown and _watched == null:
				people.abandon("its figure gone")
			elif measuring != null and measuring.shown and _watched_under != [step(), map.on]:
				people.abandon("the step or the density map changed under it")
			stands = people.trial != null and _watched != null and standing.call()
			tried = stands and all_drawn.call()
			_undrawn += int(stands and not tried)
			if tried:
				people.trial.width = clampf(_width(_watched), 0.01, 1.0)
			people.step = step()
			people.measure(Vector2(frame_ms, work - (_off_avatar.core_ms if _off_avatar != null and _off_avatar.visible and _off_since == 0 else 0.0)), tried, stands and not tried)
			if people.trial != null and people.trial.own and is_instance_valid(own) and own.way != null and own.way.key == people.trial.key:
				var said := people.judge_own(own.core_ms)
				if said != "":
					print("quality: worn, %s" % said)
			if people.trial != null and people.trial.off_view():
				_draw_off_view(people.trial)
			elif measuring != null and measuring.shown and people.trial == null:
				print("quality: %s" % people.why)
			if measuring != null and people.trial == null:
				_watched = null
			var over := people.over_main(budget_ms * Governor.LINE)
			if over > 0.0:
				_take_back(over)
		if _off_view != null and (people.trial == null or not people.trial.off_view()):
			_off_avatar.let_go()
			_off_view.queue_free()
			_off_view = null
			_off_sun = null
			_off_camera = null
			_off_avatar = null
			_off_way = null
		_warm += delta
		if pin < 0 and _warm > WARMUP_S:
			var was := governor.level
			# A file tried in the scene goes again within a few frames if it passes the line, once its pipelines are compiled: a
			# step taken for what is drawn of it before then would throw its reading away. One still compiling after that long
			# is load like any other, and so is the scene while a file is drawn off the view: with no step taken then, a Steam
			# Frame whose rate that halved, its GPU's clock falling with it, stayed there for 30 s.
			if stands and (tried or _undrawn <= People.FRAMES):
				governor.try_file(budget_ms, dt)
			else:
				# A climb would take the room a file is measured in, and throw away the reading of one let in to the scene: only
				# the way back from a stall goes first, or one file after another holds it for a minute.
				if people.trial != null and not governor.owes():
					governor.stay()
				governor.step(frame_ms, budget_ms, dt, _settled, not covered.call())
				if governor.level < was and people.trial != null:
					people.trial.room.x -= governor.rise
			if governor.level != was:
				print("quality: step %d to %d, the GPU at %.1f ms of %.1f, %s, at %.3f s" % [was, governor.level, frame_ms, budget_ms, governor.why, now / 1e6])
			_say_spell(now)
	if priming() and _unfoveated_frames == 0 and drawn:
		_primed += 1
		if not priming():
			rungs_primed.emit()
	var n := _priming[_primed / PRIME_FRAMES] if priming() else step()
	var at := ladder[n]
	if _foveates and fresh and pin < 0 and _warm > WARMUP_S and at.foveation > 0:
		var was_on := map.on
		map.step(frame_ms, budget_ms, delta)
		if map.on != was_on:
			print("quality: foveation map %s, the GPU at %.1f ms, %s" % ["on" if map.on else "off", frame_ms, map.why])
			_applied = -1
	if _unfoveated_frames > 0 and drawn:
		_unfoveated_frames -= 1
		if _unfoveated_frames == 0:
			_drawn_scales[_xr.render_target_size_multiplier] = true
			if _foveates:
				_foveate(at)
	if n != _applied:
		_apply(at, n)
	_settled = _flora.approach(at, delta)
	if _look != null and _look.sun.shadow_enabled != at.shadows:
		_look.sun.shadow_enabled = at.shadows
		_look.shade_ground()
	if rooms != at.rooms:
		rooms = at.rooms
		Interior.lit = rooms
	if _look != null:
		_look.sun.shadow_blur = Look.SHADOW_BLUR_SOFT if at.soft_shadows else Look.SHADOW_BLUR
	var scale := at.scale_3d if _xr != null else at.scale_3d * at.render_scale
	if not is_equal_approx(view.scaling_3d_scale, scale):
		view.scaling_3d_scale = scale
	if _masonry != null:
		_settled = Wall.approach(at, delta, _masonry) and _settled


## Prints what held the steps of a fall once they are back, and every SAY_SECONDS until then.
func _say_spell(now: int) -> void:
	var back := governor.spell_over
	if back != null:
		governor.spell_over = null
		spells.append(back)
		print("quality: step %d is back from step %d, %s, at %.3f s" % [back.from, back.lowest, back.said(), now / 1e6])
		_say_s = 0.0
	var spell := governor.spell
	if spell == null or spell.seconds < _say_s + SAY_SECONDS:
		_say_s = minf(_say_s, spell.seconds if spell != null else 0.0)
		return
	_say_s = spell.seconds
	print("quality: %s down at step %d, %s, at %.3f s" % [", ".join(spell.down().map(func(n: int) -> String: return "step %d%s" % [n, " (%.1f ms with it)" % spell.reads[n] if spell.reads[n] >= 0.0 else ""])), governor.level, spell.said(), now / 1e6])


## Takes back the file drawn whose figures take the main thread the least of those that free the `over` ms it is past its
## line, or the most where none does: no step down frees that thread, and room left over has other files tried in it.
func _take_back(over: float) -> void:
	var takes := {}
	for a: Avatar in [own] + get_tree().get_nodes_in_group(Avatar.DRAWN):
		if is_instance_valid(a) and a.way != null and people.cost(a.way.key).y > 0.0:
			takes[a.way.key] = takes.get(a.way.key, 0.0) + people.cost(a.way.key).y
	if takes.is_empty():
		return
	var enough := takes.keys().filter(func(key: String) -> bool: return takes[key] >= over + People.SLACK)
	var taken: String = enough.reduce(func(a: String, b: String) -> String: return a if takes[a] <= takes[b] else b) if not enough.is_empty() else takes.keys().reduce(func(a: String, b: String) -> String: return a if takes[a] >= takes[b] else b)
	print("quality: a file taken back for its %.2f ms of the main thread, %.2f ms past its line" % [takes[taken], over])
	people.take_back(taken, over)


## Draws the file of `trial` off the view at its rung's width, framed as near as it stands whole in view, or its wearer's
## own as they see it looking down, and gives People the time of the frame before.
func _draw_off_view(trial: People.Trial) -> void:
	if _off_view == null:
		# Another player's is offered once when this is done, so the figure that stands in view is built by then too.
		if not built(_off_way, 1 if _off_way.own else 2):
			trial.waited = 0
			return
		_off_view = SubViewport.new()
		_off_view.own_world_3d = true
		_off_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var a := Avatar.drawn(_off_way.worn, Color.WHITE, trial.key, _off_way)
		_off_view.add_child(a)
		a.stand()
		if _off_way.own:
			a.layer_for_wearer()
		_off_avatar = a
		if _look != null:
			_off_sun = _look.sun.duplicate(0)
			_off_view.add_child(_off_sun)
		var camera := Camera3D.new()
		camera.fov = rad_to_deg(_fov())
		_off_view.add_child(camera)
		if _off_way.own:
			camera.cull_mask = EYES_LAYER | PEOPLE_LAYER
			camera.near = Rig.NEAR
			camera.transform = a.eyes * Transform3D(Basis(Vector3.RIGHT, OWN_PITCH))
		else:
			var middle := a.eyes.origin - Vector3(0, a.eye_height * 0.2, 0)
			camera.look_at_from_position(middle + Vector3.FORWARD * a.eye_height * 0.3 / tan(_fov() / 2.0), middle)
		_off_camera = camera
		_off_mask = camera.cull_mask
		_off_whole = false
		_show_off_view(false)
		add_child(_off_view)
		# Evaluated only in the frames that show it: that takes the main thread as much as the view does.
		a.set_process(false)
		RenderingServer.viewport_set_measure_render_time(_off_view.get_viewport_rid(), true)
		_off_ms = 0.0
		_off_under = []
	# One view drawn as wide as all the eyes together covers as many of the figure's pixels as they do.
	var eyes := Vector2(_xr.get_render_target_size()) * sqrt(_xr.get_view_count()) if _xr != null else view.get_visible_rect().size
	var size := Vector2i((eyes * view.scaling_3d_scale * trial.rungs[trial.rung]).max(Vector2.ONE))
	var under := [size, view.msaa_3d, _look != null and _look.sun.shadow_enabled and not _off_way.plain]
	var rid := _off_view.get_viewport_rid()
	if under != _off_under:
		_off_under = under
		# Its samples first: sized first, it is allocated whole twice.
		_off_view.msaa_3d = view.msaa_3d
		_off_view.size = size
		if _off_sun != null:
			_off_sun.shadow_enabled = under[2]
		_empty_frames.clear()
		_off_avatar.visible = _empty.has(under)
		trial.start_over()
		_off_most = Vector2.ZERO
	_read_off_view(Vector2(RenderingServer.viewport_get_measured_render_time_gpu(rid), RenderingServer.viewport_get_measured_render_time_cpu(rid)), nothing_skipped(rid))


## Shows the file to the view it is drawn in off the view, or nothing: the engine times no view that is not drawn in the
## next frame too.
func _show_off_view(shown: bool) -> void:
	_off_camera.cull_mask = _off_mask if shown else 0
	if _off_sun != null:
		_off_sun.visible = shown
	if shown and _off_avatar.visible:
		_off_avatar.evaluate(get_process_delta_time())
	_off_since = 0 if shown else _off_since + 1


## Takes `ms`, what the timer reads this frame of the view a file is drawn in off the view, and `whole`, whether the frame
## before drew all it was given there. The timer reads a frame two or three after it, and of one that shows the file far
## more than of the others, so the dearest of those from one showing to the next is that one's.
func _read_off_view(ms: Vector2, whole: bool) -> void:
	if _off_since == 0:
		_off_whole = whole
	if ms.x > _off_most.x and ms.x != _off_ms:
		_off_most = ms
	_off_ms = ms.x
	if _off_since < People.EVERY - 1:
		_show_off_view(false)
		return
	var most := _off_most
	_off_most = Vector2.ZERO
	if most.x > 0.0:
		var taken: Variant = less_empty(most, _off_under)
		if taken == null:
			people.trial.start_over()
			_off_avatar.visible = _empty.has(_off_under)
		else:
			var said := people.probe(taken + Vector2(0.0, _off_avatar.core_ms), _off_whole)
			if said != "":
				print("quality: %s" % said)
	_show_off_view(true)


## `ms` of a view drawn `under` some settings, less what it takes empty, or null while `ms` is of it empty, to learn that.
func less_empty(ms: Vector2, under: Array) -> Variant:
	if _empty.has(under):
		return (ms - _empty[under]).max(Vector2.ZERO)
	_empty_frames.append(ms)
	if _empty_frames.size() == Map.SETTLE_FRAMES + Map.TRIAL_FRAMES:
		_empty[under] = People.median(_empty_frames.slice(Map.SETTLE_FRAMES))
		_empty_frames.clear()
		print("quality: the view a file is priced in takes %s empty at %s" % [People.said(_empty[under]), under[0]])
	return null


## Once per step, so a measurement that sets a knob itself (Driver's `antialias`) keeps it while the step holds.
func _apply(at: Step, n: int) -> void:
	_applied = n
	view.msaa_3d = at.msaa
	if _look != null:
		_look.env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY if at.reflections else Environment.REFLECTION_SOURCE_DISABLED
	if _xr == null:
		return
	if not is_equal_approx(_xr.render_target_size_multiplier, at.render_scale):
		_xr.render_target_size_multiplier = at.render_scale
		_unfoveated_frames = 0 if _drawn_scales.has(at.render_scale) else FRESH_SWAPCHAIN_FRAMES
		print("quality: step %d swapchain %.2f msaa %dx foveation %d" % [n, at.render_scale, 2 << (at.msaa - 1), at.foveation])
	if _foveates:
		_foveate(at)
		_xr.foveation_level = at.foveation


## The Mobile renderer reads the runtime's foveation map only with the view's VRS mode at XR.
func _foveate(at: Step) -> void:
	view.vrs_mode = Viewport.VRS_XR if at.foveation > 0 and map.on and _unfoveated_frames == 0 else Viewport.VRS_DISABLED


## Prices each way of drawing a player's file by its own frames, and lets it in only within the headroom its own step's
## frames leave ("People past the headset" in docs/design.md). A price or a reading is x the GPU's milliseconds and y the
## main thread's.
class People:
	## `tried`: only the figure being measured in the scene goes; else every one drawn that way.
	signal refused(key: String, tried: bool)
	## The headroom is measured afresh: figures standing in for a file may be offered again.
	signal reopened
	const FRAMES := 36
	## A file let in counts against the headroom until the median of the frames holds it.
	const SHOWN_FRAMES := FRAMES / 2 + 1
	## A measurement unfinished after this many frames ends, since its figure may never stand in view.
	const PATIENCE := FRAMES * 10
	## Frames off the view that skipped some of the file, its pipelines compiling, wear PATIENCE only past this many: with a
	## cold cache a Steam Frame took 420, and a file left there was drawn over again.
	const COMPILING := FRAMES * 20
	## A file is drawn off the view in one frame of this many: beside the garden it can be past the refresh, and every frame
	## late holds a Steam Frame at half its rate, where one alone is caught up. The timer reads a frame within them.
	const EVERY := 4
	## Shares of the eyes' width the file is drawn at off the view: the first, then the least of the others as wide as it
	## stands in the scene, or the last, from which what it takes there is reckoned. The whole width is not drawn: it takes
	## a Steam Frame 1.5 ms empty, which beside the file and the garden missed refreshes.
	const WIDTHS: PackedFloat32Array = [0.125, 0.25, 0.5]
	## The offers a file refused in the scene first sits out: main-thread time swings by more from one second to the next than
	## some files take of it.
	const RETRY := 8
	const RETRY_MAX := 128
	## The share of what a file last took the main thread that must be free for it to be read again: two readings of one
	## differ by half at most, and one of a file with 0.02 ms free of its 4.5 cost a PC two refreshes.
	const REREAD := 0.5
	## Off the view another player's file is refused on the GPU's time only past this many times the headroom, since it can take far
	## less in the scene, where it covers what it stands before; on this many readings in a row, without the median, since
	## twelve frames of a file far over the line are seconds of dropped frames.
	const DEAR := 3.0
	const DEAR_FRAMES := 2
	## Frames in a row of the wearer's own body, worn while it is priced, past the main thread's headroom that refuse it: off
	## the view that took a Steam Frame ten seconds, each at half its rate.
	const OWN_FRAMES := 8
	## Frames with nothing measured whose median main-thread time past its line has a file taken back: three seconds at 72 Hz.
	const PAST := FRAMES * 6
	## Milliseconds of the main thread's line files are let in under, which a second's median swings by: let in up to the
	## line, one was soon taken back, and the files tried in its place made late frames.
	const SLACK := 0.25
	## The main thread's line, of the GPU's. No step down frees the main thread, and one frame a wait held up has only its
	## slack to catch up in: on a Steam Frame, eight players at 0.75 of the period took up to a second.
	const MAIN := 0.875

	## How much more headroom a file refused off the view waits for: what is left swings by less than this at one step.
	const GROWN := 0.25

	enum Read {NOT, PART, OFF_VIEW, SCENE}

	## What is known of one way of drawing a file.
	class File:
		## Its price, and where it was read: nowhere, off the view short of its last width, there whole, or by its frames in the
		## scene, only where those held the line.
		var read := Read.NOT
		var ms := Vector2.ZERO
		## The share of the eyes' width and the step it was read at.
		var width := 1.0
		var step := 0
		## Whether a figure of it is let in by its price.
		var fitted := false
		## What it took off the view, at `off_width`: of the main thread's time its lowest frame, the least it can take, since
		## that thread slows to half for seconds at a time.
		var off := Vector2.ZERO
		var off_width := 1.0
		## What it took where it was refused, never part of its price, and where that was read; one reading may be of a spike,
		## so only where the last two `agreed` is it held out unread, by the lower of them, `bound`.
		var taken := Vector2.ZERO
		var bound := Vector2.ZERO
		var where := Read.NOT
		var taken_width := 1.0
		var taken_step := 0
		var agreed := false
		var main_refused := false
		## The offers left before it is offered again, since it was taken back (`take_back`).
		var taken_back := 0
		## Whether it is held out, and the headroom it was last held to.
		var held := false
		var room := Vector2.ZERO
		## The offers it sits out, those it sits out after the next measuring that fails, and whether it is offered before that where
		## the headroom holds what it took.
		var sits := 0
		var next := 0
		var early := false
		## The headroom it was last refused off the view in, zero where it was not.
		var short := Vector2.ZERO
		## The share of the eyes' width its figure stood at as it was last refused.
		var from := 0.0
		## Whether it had the ladder step down since it was last measured.
		var asked := false
		## The round of offers a figure standing in for it was last offered in, and the width it stood at.
		var offered := -2
		var stood := 1.0
		## GPU time the ladder could free for it then.
		var given := 0.0

		## Whether a figure at `share` of the eyes' width, at step `now`, takes no more than `ms`.
		func covers(share: float, now: int) -> bool:
			return now >= step and share <= width * 1.25

		## `ms`, reckoned up to a figure at `share` and never down.
		func at(share: float) -> Vector2:
			return ms * Vector2(maxf(1.0, pow(share / width, 2.0)), 1.0)

		## The least another player's figure at `share` can take in the scene, by what it took off the view.
		func floor_at(share: float) -> Vector2:
			return off * Vector2(minf(1.0, pow(share / off_width, 2.0)) / DEAR, 1.0)

		## What a figure at `share` took where the frame was `with` it and `without`; where that is nothing, the view turned to
		## less meanwhile, and it is the least it can take.
		func took(with: Vector2, without: Vector2, share: float) -> Vector2:
			var low := floor_at(share)
			var over := with - without
			return Vector2(over.x if over.x > 0.0 else low.x, maxf(over.y, low.y))

		## The least a figure at `share` can take at step `now`, by what was read.
		func least(share: float, now: int, own: bool) -> Vector2:
			if own:
				return ms
			var out := floor_at(share)
			if where == Read.SCENE and agreed and now <= taken_step:
				out.x = bound.x * minf(1.0, pow(share / taken_width, 2.0))
			elif fitted and read == Read.SCENE and now <= step:
				out.x = ms.x * minf(1.0, pow(share / width, 2.0))
			elif where == Read.SCENE and now >= taken_step and share <= taken_width * 1.25:
				out.x = minf(out.x, bound.x)
			if agreed and (where == Read.SCENE or main_refused):
				out.y = maxf(out.y, main_bound())
			return out

		## The main thread's headroom two refusals that agree hold it out of: past what that thread refused, where that swings.
		func main_bound() -> float:
			return bound.y + (SLACK if main_refused else 0.0)

		func reads(took_there: Vector2, share: float, now: int, at_read: Read) -> void:
			ms = took_there
			width = share
			step = now
			read = at_read

		func reads_off(took_there: Vector2, low_cpu: float, share: float, now: int, whole: bool) -> void:
			off = Vector2(took_there.x, low_cpu if off.y == 0.0 else minf(off.y, low_cpu))
			off_width = share
			if not fitted:
				reads(took_there, share, now, Read.OFF_VIEW if whole else Read.PART)

		func refuse(took_there: Vector2, share: float, now: int, at_read: Read, by_main := false) -> void:
			# A file takes the main thread the same at any step and width, and off the view as in the scene.
			agreed = by_main and main_refused or not by_main and not main_refused and where == at_read and now == taken_step and share <= taken_width * 1.25 and taken_width <= share * 1.25
			bound = taken.min(took_there) if agreed else took_there
			taken = took_there
			where = at_read
			main_refused = by_main
			taken_width = share
			taken_step = now

		## Whether it may go before its offers are sat out, where the headroom is `headroom`, `most` with what the ladder can free.
		func goes_early(share: float, now: int, headroom: Vector2, most := headroom) -> bool:
			var further := share * 1.25 <= from
			if where == Read.SCENE:
				return early and (further or now >= taken_step and share <= taken_width * 1.25) and People.fits(taken * Vector2(minf(1.0, pow(share / taken_width, 2.0)), 1.0), headroom)
			var grown := most - short - short.abs() * GROWN
			return early and (grown.y >= 0.0 if main_refused else grown.x >= 0.0 or further)

		## Held to `headroom`, past which it was refused, or its price is.
		func hold(headroom: Vector2) -> void:
			held = true
			room = headroom
			if where == Read.NOT or where != Read.SCENE and not fitted:
				taken = ms
				bound = bound.min(ms) if agreed else ms
				where = read
				taken_width = width
				taken_step = step

		func let_in() -> void:
			fitted = true
			held = false
			where = Read.NOT
			agreed = false
			main_refused = false
			sits = 0
			next = 0
			asked = false

		func sit_out(offers: int, unless_it_fits: bool) -> void:
			sits = maxi(next, offers)
			next = mini(sits * 2, RETRY_MAX)
			asked = false
			early = unless_it_fits

	## What a file read `narrow` and `wide` off the view at the two of `rungs` takes at `share`: a part fixed and a part by its pixels.
	static func reckoned(narrow: Vector2, wide: Vector2, rungs: PackedFloat32Array, share: float) -> Vector2:
		var pixels := minf(maxf(wide.x - narrow.x, 0.0) / (rungs[1] * rungs[1] - rungs[0] * rungs[0]), wide.x / (rungs[1] * rungs[1]))
		return Vector2(wide.x + pixels * (share * share - rungs[1] * rungs[1]), wide.y)

	## A file let in to be measured, by Map's settle and trial at each rung off the view and then in it: `limit` is the
	## line its frames in view are held to, and `before` the median it adds to, with what files let in still take, both read as
	## it is let in to the view.
	class Trial:
		var key: String
		var before: Vector2
		var limit: Vector2
		var settle := Map.SETTLE_FRAMES
		var frames := PackedVector2Array()
		var waited := 0
		var skipped := 0
		## The headroom as it was let in to be drawn off the view, and the price of the figure it was to replace within it.
		var room: Vector2
		var freed: Vector2
		## The share of the eyes' width it stands at.
		var width: float
		## Its time off the view at the last rung, and the main thread's lowest but one at this one.
		var seen := Vector2.ZERO
		var low_cpu := INF
		var own: bool
		## GPU readings in a row off the view past DEAR times the headroom. Drawn alone, a reading there holds no spike of
		## the garden's.
		var dear := 0
		## The main thread's time each frame of the wearer's own body took, worn meanwhile, since one within the headroom.
		var own_past := PackedFloat32Array()
		## The two of WIDTHS it is drawn at off the view, and which it is at; past the last, it waits to be drawn in view.
		var rungs: PackedFloat32Array
		var rung := 0
		var shown := false
		## Whether it stood in view with nothing left out yet.
		var whole := false

		func off_view() -> bool:
			return rung < rungs.size()

		func _init(file: String, headroom: Vector2, replaced := Vector2.ZERO, share := 1.0, wearers := false) -> void:
			key = file
			room = headroom
			freed = replaced
			width = share
			own = wearers
			rungs = [WIDTHS[0], WIDTHS[1] if share <= WIDTHS[1] else WIDTHS[2]]

		func start_over() -> void:
			settle = Map.SETTLE_FRAMES
			frames.clear()
			dear = 0

	var why := ""
	## The GPU's part of the wearer's own body's price, kept for when they look at it.
	var kept_ms := 0.0
	var trial: Trial
	## GPU time the ladder can free for a file (Governor.freed), and what one that fits with it asks for.
	var gives := 0.0
	var wants := 0.0
	var _ms := PackedVector2Array()
	## [a file's cost, the frames measured since it was let in, its key].
	var _let_in: Array[Array] = []
	## By key, each way of a file offered.
	var _files := {}
	## The step the frames are drawn at.
	var step := 0
	## Rounds of offers so far.
	var _round := 0
	## Frames until the window holds none from before a measurement ended.
	var _stale := 0
	## Whether the ladder is getting over a spike (`Governor.recovering`), when no file starts being measured: under one it
	## would stay down.
	var recovering := false
	## The wearer's own body, by its file's key, that gave way and is still drawn.
	var _yields := ""
	## A file just refused in the scene, the frame's time with it and the line it was held to.
	var _refused: File
	var _refused_at := Vector2.ZERO
	var _refused_line := Vector2.ZERO
	var _idle := 0
	## The main thread's time in the last frames nothing was measured in, since a file was last taken back.
	var _unmeasured := PackedFloat32Array()

	func measured() -> bool:
		return _ms.size() == FRAMES

	static func fits(cost: Vector2, room: Vector2) -> bool:
		return cost.x <= room.x and cost.y <= room.y

	static func median(values: PackedVector2Array) -> Vector2:
		var x := PackedFloat32Array()
		var y := PackedFloat32Array()
		for v in values:
			x.append(v.x)
			y.append(v.y)
		return Vector2(Quality.median(x), Quality.median(y))

	static func said(ms: Vector2) -> String:
		return "%.2f ms of GPU and %.2f of CPU" % [ms.x, ms.y]

	## `ms`, a frame's time; `in_view`, whether the figure being measured stands whole in it, all drawn.
	## `compiling`: it stands there with something not drawn yet.
	func measure(ms: Vector2, in_view := false, compiling := false) -> void:
		if _stale > 0:
			_stale -= 1
			if _stale == 0 and _refused != null:
				_read_without()
			if _stale == 0 and trial != null:
				_round += 1
				reopened.emit()
		elif trial == null:
			_idle += 1
			if _idle >= FRAMES:
				_idle = 0
				_round += 1
				reopened.emit()
				for f: File in _files.values():
					f.sits = maxi(f.sits - 1, 0)
					f.taken_back = maxi(f.taken_back - 1, 0)
			_unmeasured.append(ms.y)
		if trial != null and trial.shown:
			_try(ms, in_view, compiling)
		elif trial != null:
			trial.waited += 1
			if trial.waited > PATIENCE:
				abandon("not drawn in %d frames" % PATIENCE)
		_ms.append(ms)
		if _ms.size() > FRAMES:
			_ms.remove_at(0)
		for i in _let_in.size():
			_let_in[i][1] += 1
		_let_in = _let_in.filter(func(l: Array) -> bool: return l[1] < SHOWN_FRAMES)

	## `freed`: the price of what the file would be drawn in place of, which the frames measured already hold; `width`: the
	## share of the eyes' width it stands at. A file past the headroom that a step down (`gives`) makes room for asks for it
	## (`wants`) and is offered again once the headroom is measured under it. A wearer's `own` body never stands whole in view,
	## so what it took off the view, drawn as they see it, is its price, whose GPU part the frames hold only as they look at it
	## (`kept_ms`). Theirs is drawn already, so it is tried off the view with no headroom left on the main thread, which it may
	## be what takes: no step down frees that.
	func admit(key: String, line_ms: float, freed := Vector2.ZERO, own := false, width := 1.0) -> bool:
		width = 1.0 if own else clampf(width, 0.01, 1.0)
		var frame := median(_ms)
		var room := _headroom(line_ms) + freed
		var most := room + Vector2(0.0 if own else gives, 0.0)
		var f: File = _files.get_or_add(key, File.new())
		if not own and freed == Vector2.ZERO:
			f.offered = _round
			f.stood = width
			f.given = gives
		if trial != null and trial.key == key and not trial.off_view() and not trial.shown and _stale == 0:
			return _show(f, line_ms, room, most, freed, width)
		# The wearer's is worn whether priced or not, so it goes first.
		if own and trial != null and not trial.own and f.read == Read.NOT and f.sits == 0:
			abandon("the wearer's own waits for its price")
		if trial != null or _stale > 0:
			why = "the headroom held while a file is measured"
			return false
		if own and _gives_way(f, room):
			return false
		if f.fitted and (own or f.covers(width, step)) and fits(f.ms, room):
			why = "%s measured of a headroom of %s, the frame at %s of a %.2f ms line" % [said(f.ms), said(room), said(frame), line_ms]
			_let_in.append([(f.ms - freed) * Vector2(float(not own), 1.0), 0, key])
			f.held = false
			return true
		var least := f.least(width, step, own)
		var again := false
		# One not read yet is, off the view, while the main thread still makes the refresh, so it is held out by a price.
		var period := line_ms / Governor.LINE
		var unread := f.read == Read.NOT and (own or fits(Vector2.ZERO, most + Vector2(0.0, period - _line(line_ms).y)))
		if not fits(least, most) and not unread:
			f.hold(most)
			# One reading off the view may be of a spike too.
			again = f.read != Read.NOT and (not f.fitted or least.y > most.y) and not (f.agreed and (f.where != Read.SCENE or f.main_bound() > most.y if least.y > most.y else step <= f.taken_step)) and f.sits == 0 and fits(Vector2.ZERO, most)
			# Read again it takes the main thread that much again: where that misses the refresh, one reading holds it out.
			again = again and (own or frame.y + f.off.y <= period * Governor.LINE) and most.y >= maxf(least.y, f.taken.y if f.main_refused else 0.0) * REREAD
			if not again:
				why = "%s for %s, the frame at %s of a %.2f ms line" % [said(most), said(least), said(frame), line_ms]
				return false
		elif f.sits > 0 and not f.goes_early(width, step, room, most):
			why = "waiting %d offers after its last measuring" % f.sits
			f.hold(f.short if f.short != Vector2.ZERO and f.where != Read.SCENE else room)
			return false
		if recovering and not own:
			why = "waiting for the ladder to get over a spike"
			return false
		trial = Trial.new(key, most, freed, width, own)
		if f.read >= Read.OFF_VIEW and not again:
			trial.rung = trial.rungs.size()
			return _show(f, line_ms, room, most, freed, width)
		# The step gives way before it is drawn there too, beside the garden: for one not read yet, where the ladder can give
		# more than it leaves; else for what the file took there. What the main thread refused no step makes room for.
		if not own and fits(Vector2.ZERO, most):
			if f.read == Read.NOT:
				wants = gives if room.x < gives else 0.0
			elif not (f.where != Read.NOT and f.main_refused):
				wants = clampf(f.off.x - room.x, 0.0, gives)
		why = "to be measured off the view%s, a headroom of %s" % [" again" if again else "", said(most)]
		return false

	## Draws the file, past the rungs, in the scene to be measured, unless the headroom left it meanwhile.
	func _show(f: File, line_ms: float, room: Vector2, most: Vector2, freed: Vector2, width: float) -> bool:
		var least := f.least(width, step, trial.own)
		if not fits(least, most):
			if not trial.own and not fits(trial.freed, freed):
				why = "held for the figure whose price its headroom counted, %s" % said(trial.freed)
				return false
			why = "a file past the headroom left by the time it was offered, %s of %s" % [said(least), said(room)]
			f.sit_out(RETRY, not f.asked)
			f.short = Vector2.ZERO
			f.hold(most)
			_refuse()
			return false
		if trial.own:
			why = "%s off the view of a headroom of %s" % [said(f.ms), said(room)]
			_price(f.ms, Read.OFF_VIEW)
			return true
		var there := f.at(width)
		if f.where == Read.SCENE and step <= f.taken_step:
			there.x = maxf(there.x, f.bound.x * minf(1.0, pow(width / f.taken_width, 2.0)))
		if there.x > room.x and gives > 0.0 and there.y <= room.y and not f.asked:
			f.asked = true
			trial.waited = 0
			wants = minf(there.x - room.x, gives)
			why = "a file taking %s, past a headroom of %s" % [said(there), said(room)]
			_stale = FRAMES
			return false
		why = "to be measured in view, a headroom of %s" % said(room)
		trial.width = width
		trial.limit = _line(line_ms)
		trial.before = trial.limit - room
		trial.shown = true
		trial.waited = 0
		trial.skipped = 0
		return true

	## The view may have turned to dearer scenery as a file was tried: it took no more than what the frames after it are short
	## of those with it.
	func _read_without() -> void:
		var after := median(_ms)
		var took := _refused.took(_refused_at, after, _refused.taken_width).min(_refused.taken)
		if took != _refused.taken:
			_refused.taken = took
			_refused.bound = took.min(_refused.bound)
			_refused.early = not fits(took, _refused_line - after)
		_refused = null

	## The ways of read `source`, own or another's, held out, each as [way, GPU ms, CPU ms, GPU room, CPU room, where those
	## were read].
	func held_out(source: String, own: bool) -> Array:
		var out := []
		for key: String in _files:
			var f: File = _files[key]
			if f.held and key.begins_with(source) and key.ends_with("#own") == own:
				out.append([key.trim_prefix(source).trim_suffix("#own"), snappedf(f.taken.x, 0.001), snappedf(f.taken.y if own else maxf(f.taken.y, f.off.y), 0.001), snappedf(f.room.x, 0.001), snappedf(f.room.y, 0.001), ["unmeasured", "off the view", "off the view", "in the scene"][f.where]])
		return out

	## Lets the wearer's own body, priced as file `key`, in where its price fits, whatever is being measured.
	func admit_priced(key: String, line_ms: float, freed: Vector2) -> bool:
		if not _files.has(key) or not _files[key].fitted or not fits(cost(key), _headroom(line_ms) + freed) or _gives_way(_files[key], _headroom(line_ms) + freed):
			return false
		_let_in.append([(cost(key) - freed) * Vector2(0.0, 1.0), 0, key])
		return true

	## Whether the wearer's own body stays drawn as file `key`, whose price the frames hold. Once it gave way it does not again
	## for as many offers as a file refused sits out.
	func stays(key: String, line_ms: float) -> bool:
		if cost(key) == Vector2.ZERO:
			return false
		var f: File = _files[key]
		_yields = ""
		if trial != null or _stale > 0 or f.sits > 0 or not _gives_way(f, _headroom(line_ms) + Vector2(0.0, f.ms.y)):
			return true
		_yields = key
		return false

	## The wearer's own body is drawn as file `key` no more: only then has one that gave way done so, its next way being built
	## meanwhile.
	func redrawn(key: String) -> void:
		if _yields == key and _files.has(key):
			_files[key].sit_out(RETRY, false)
		_yields = ""

	## Holds the wearer's own body, priced as `f`, out of `room` where it takes the main thread's time a player standing in for
	## their file waits for: its wearer seldom looks at it, and no step frees that time.
	func _gives_way(f: File, room: Vector2) -> bool:
		if not f.fitted:
			return false
		for key: String in _files:
			var other: File = _files[key]
			if key.ends_with("#own") or not other.held or other.offered < _round - 1:
				continue
			var needs := other.least(other.stood, step, false)
			needs.y = maxf(needs.y, other.taken.y)
			if needs.x <= room.x + other.given and needs.y <= room.y and needs.y > room.y - f.ms.y:
				why = "the wearer's own body, %s, gives way to another player's file" % said(f.ms)
				f.hold(room - Vector2(0.0, needs.y))
				return true
		return false

	## How far the main thread's median is past its line, by the last PAST frames nothing was measured in and by the last
	## FRAMES too, since what took it may be gone; 0 where it is not, or it is not known.
	func over_main(line_ms: float) -> float:
		if _unmeasured.size() < PAST or trial != null or _stale > 0:
			return 0.0
		var line := line_ms * MAIN
		var over := Quality.median(_unmeasured) - line
		_unmeasured = _unmeasured.slice(FRAMES)
		return over if median(_ms).y > line else 0.0

	## Has every figure drawn the way `key` stand in, the main thread `over` ms past its line with it. Its file's other ways
	## wait with it (`taken_back`), for the most offers a refused one does: it fitted once and would come straight back.
	func take_back(key: String, over: float) -> void:
		var f: File = _files[key]
		f.taken_back = RETRY_MAX
		f.hold(f.ms - Vector2(0.0, over))
		_unmeasured.clear()
		_remeasure()
		refused.emit(key, false)

	## Whether one of `ways` was taken back and waits.
	func taken_back(ways: Array[Avatar.Way]) -> bool:
		return ways.any(func(w: Avatar.Way) -> bool: return _files.has(w.key) and _files[w.key].taken_back > 0)

	## Gives back the headroom file `key` was just let in to, not being drawn yet.
	func hold_back(key: String) -> void:
		if trial != null and trial.shown and trial.key == key:
			trial = null
			return
		var at := _let_in.rfind_custom(func(l: Array) -> bool: return l[1] == 0 and l[2] == key)
		if at >= 0:
			_let_in.remove_at(at)

	## Whether file `key` is priced or held out.
	func judged(key: String) -> bool:
		return _files.has(key) and (_files[key].fitted or _files[key].held)

	## Lets the file in at `ms`, read in its frames there.
	func _price(ms: Vector2, where := Read.SCENE) -> String:
		var f: File = _files[trial.key]
		f.reads(ms, trial.width, step, where)
		f.let_in()
		return _end()

	## Turns the figure measured down for what it took in the scene, where the frame was at `drawn`. It sits out offers, twice
	## as many each time, before another is measured, unless the headroom comes to hold that.
	func _turn_down(took: Vector2, drawn: Vector2) -> void:
		var f: File = _files[trial.key]
		var room := trial.limit - trial.before
		f.refuse(took, trial.width, step, Read.SCENE, drawn.x <= trial.limit.x)
		f.sit_out(RETRY, not fits(took, room))
		f.from = trial.width
		f.hold(room)
		_refused = f
		_refused_at = drawn
		_refused_line = trial.limit
		_refuse()

	## What file `key` was measured to cost where it last stood, zero unmeasured.
	func cost(key: String) -> Vector2:
		return _files[key].ms if _files.has(key) and _files[key].fitted else Vector2.ZERO

	## Ends the measuring of a file unpriced, its figure standing in for it until it is offered again, after as many offers
	## as it sat out last time, doubled, so a file that cannot be measured leaves the measuring to others.
	func abandon(reason: String) -> void:
		var f: File = _files.get_or_add(trial.key, File.new())
		f.sit_out(1, false)
		f.short = Vector2.ZERO
		f.hold(trial.room)
		why = "a file left unmeasured, %s" % reason
		_refuse()

	## `cpu_ms`, the main thread's time a frame of the wearer's own body took, drawn the way being priced. Returns what it
	## decided, if anything.
	func judge_own(cpu_ms: float) -> String:
		if cpu_ms <= trial.room.y:
			trial.own_past.clear()
			return ""
		trial.own_past.append(cpu_ms)
		if trial.own_past.size() < OWN_FRAMES:
			return ""
		trial.low_cpu = Array(trial.own_past).min()
		return _past_off_view(Vector2(0.0, trial.low_cpu), 1.0, false)

	## `ms`, the time of a frame off the view, which draws the file alone at its rung of the eyes' width;
	## `drawn`, whether that frame drew all of it. Returns what it decided, if anything. A reading the timer has not
	## settled to is of this rung or a narrower one, so one past the headroom is never under the rung's cost.
	func probe(ms: Vector2, drawn: bool) -> String:
		if not drawn:
			trial.start_over()
			trial.skipped += EVERY
			if trial.skipped <= COMPILING:
				trial.waited = maxi(trial.waited - EVERY, 0)
			return ""
		var width := trial.rungs[trial.rung]
		trial.dear = trial.dear + 1 if _hopeless(ms.x / (DEAR if trial.own else 1.0), width) else 0
		if trial.dear >= DEAR_FRAMES:
			# A first evaluation is dear on the main thread: one frame prices none of it.
			trial.low_cpu = 0.0
			return _past_off_view(Vector2(ms.x, 0.0), width, false)
		if trial.settle > 0:
			trial.settle -= 1
			return ""
		trial.frames.append(ms)
		if trial.frames.size() < Map.TRIAL_FRAMES:
			return ""
		# The lowest but one: a reading may be of a frame that did not show the file.
		var cpu := Array(trial.frames).map(func(v: Vector2) -> float: return v.y)
		cpu.sort()
		trial.low_cpu = cpu[1]
		var cost := median(trial.frames)
		trial.frames.clear()
		trial.settle = Map.SETTLE_FRAMES
		var last := trial.rung == trial.rungs.size() - 1
		if last:
			width = trial.width
			cost = reckoned(trial.seen, cost, trial.rungs, width)
		if _hopeless(cost.x, width) or (cost.y if trial.own else trial.low_cpu) > trial.room.y:
			return _past_off_view(cost, width, last)
		if last:
			_files[trial.key].reads_off(cost, trial.low_cpu, width, step, true)
		why = "a file worth trying, off the view %s at %.3f of the eyes' width, a headroom of %s" % [said(cost), width, said(trial.room)]
		trial.rung += 1
		trial.waited = 0
		trial.seen = cost
		trial.low_cpu = INF
		if not trial.off_view():
			# Drawing it held up the view's own frames, so its figures are offered once the window holds none from then.
			_stale = FRAMES
		return why

	## Whether a file reading `gpu_ms` off the view at `width` of the eyes' is past any headroom it could be tried in.
	func _hopeless(gpu_ms: float, width: float) -> bool:
		return gpu_ms * minf(1.0, pow(trial.width / width, 2.0)) > trial.room.x * (1.0 if trial.own else DEAR)

	func _past_off_view(cost: Vector2, width: float, whole: bool) -> String:
		why = "a file past the headroom off the view, %s at %.3f of the eyes' width, a headroom of %s" % [said(cost), width, said(trial.room)]
		var f: File = _files[trial.key]
		var was := f.off.x * minf(1.0, pow(width / f.off_width, 2.0))
		var same := step == f.taken_step
		f.reads_off(cost, trial.low_cpu, width, step, whole)
		# Frames dear to the GPU end it with the main thread's time unread.
		f.refuse(cost, width, step, Read.OFF_VIEW if whole else Read.PART, trial.dear < DEAR_FRAMES and (cost.y if trial.own else trial.low_cpu) > trial.room.y)
		if f.agreed and same:
			f.off.x = minf(f.off.x, was)
		# What it once took may fit where what it takes now does not.
		f.sit_out(RETRY, not fits(f.least(trial.width, step, trial.own), trial.room))
		f.short = trial.room
		f.from = trial.width
		f.hold(trial.room)
		_refuse()
		return why

	func _line(line_ms: float) -> Vector2:
		return Vector2(line_ms - kept_ms, line_ms * MAIN - SLACK)

	func _headroom(line_ms: float) -> Vector2:
		var room := _line(line_ms) - median(_ms)
		for l in _let_in:
			room -= l[0]
		return room

	func _end() -> String:
		var key := trial.key
		trial = null
		_remeasure()
		return key

	## Has the headroom measured afresh before anything is offered.
	func _remeasure() -> void:
		_stale = FRAMES
		_idle = FRAMES

	func _refuse() -> void:
		# One drawn by its price stays: the figure refused is not drawn yet.
		var tried: bool = trial.shown or _files[trial.key].fitted and not trial.own
		refused.emit(_end(), tried)

	## Out of view, its settle and frames start over.
	func _try(ms: Vector2, in_view: bool, compiling: bool) -> void:
		trial.waited += 1
		if compiling:
			trial.skipped += 1
			if trial.skipped <= COMPILING:
				trial.waited -= 1
		# A frame the view turned in tells of the one before, so one whole frame tells nothing yet.
		if in_view and trial.settle == 0 and not trial.whole:
			trial.whole = true
			trial.waited = 0
		if trial.waited > PATIENCE and trial.skipped > 0 and not trial.whole:
			# What it takes off the view is no price of what it is about to: let in by it, a file took a Steam Frame to 18 ms.
			abandon("its figure never drawn whole in view")
			return
		if trial.waited > PATIENCE:
			# It takes the main thread's time wherever it stands.
			var since := median(_ms).y
			var f: File = _files[trial.key]
			var took := Vector2(f.at(trial.width).x, maxf(f.off.y, since - trial.before.y))
			why = "a file priced off the view, its figure not in it in %d frames, at %s" % [PATIENCE, said(took)]
			if since > trial.limit.y:
				_turn_down(Vector2(f.floor_at(trial.width).x, took.y), median(_ms))
			elif f.fitted:
				f.let_in()
				_end()
			else:
				_price(took, Read.OFF_VIEW)
			return
		if not in_view:
			trial.settle = Map.SETTLE_FRAMES
			trial.frames.clear()
			return
		if trial.settle > 0:
			trial.settle -= 1
			return
		trial.frames.append(ms)
		# Past either line in most of them, that median is known: no more are drawn.
		var past := Vector2i.ZERO
		for v in trial.frames:
			past += Vector2i(int(v.x > trial.limit.x), int(v.y > trial.limit.y))
		if trial.frames.size() < Map.TRIAL_FRAMES and maxi(past.x, past.y) <= Map.TRIAL_FRAMES / 2:
			return
		var drawn := median(trial.frames)
		var cost: Vector2 = _files[trial.key].took(drawn, trial.before, trial.width)
		why = "a file measured at %s of a headroom of %s, the frame at %s with it and %s before" % [said(cost), said(trial.limit - trial.before), said(drawn), said(trial.before)]
		if 2 * maxi(past.x, past.y) <= trial.frames.size():
			_price(cost)
		else:
			_turn_down(Vector2(cost.x, maxf(drawn.y - trial.before.y, 0.0)), drawn)


## On the Quest 2 the density map can cost a view five times its frame (docs/design.md "Fixed foveation on the Quest
## 2"), in views the driver chooses, so it is tried off and on by measurement.
class Map:
	## A trial reads the median of at least this many frames over this long, after SETTLE_FRAMES for the timer.
	const TRIAL_FRAMES := 12
	const TRIAL_SECONDS := 0.5
	const SETTLE_FRAMES := 4
	## The map stays off only where the frame without it reads under this share of the frame with it.
	const SAVES := 0.8
	## Seconds under the line before the map is tried again, doubling with each trial it fails.
	const CALM_SECONDS := 2.0
	const CALM_SECONDS_MAX := 64.0
	## Seconds after a trial of the map off that saved nothing before the next.
	const RETRY_SECONDS := 8.0
	## The GPU this many times the line this long tries the map off, or ends a trial of it on, without the median,
	## which at a few frames a second takes seconds to turn.
	const DEAR := 3.0
	const DEAR_SECONDS := 0.25
	const DEAR_FRAMES := 2

	var on := true
	var why := ""
	var _recent := PackedFloat32Array()
	var _settle := 0
	var _trial := false
	var _trial_s := 0.0
	var _before := 0.0
	var _calm := 0.0
	var _over := 0.0
	var _dear := 0
	var _dear_s := 0.0
	var _dear_trial := false
	var _dear_failed := false
	var _dear_off := false
	var _wait := CALM_SECONDS
	var _since := INF

	func step(frame_ms: float, period_ms: float, dt: float) -> void:
		var line_ms := period_ms * Governor.LINE
		_since += dt
		if frame_ms > line_ms * DEAR:
			_dear += 1
			_dear_s += dt
		else:
			_dear = 0
			_dear_s = 0.0
		var dear := _dear >= DEAR_FRAMES and _dear_s >= DEAR_SECONDS
		if _trial and on and dear and frame_ms > maxf(_before, line_ms) * DEAR:
			_settle_trial(frame_ms)
			why = "dear with it on, %.1f ms against %.1f" % [frame_ms, _before]
			return
		if _settle > 0:
			_settle -= 1
			return
		_recent.append(frame_ms)
		if _trial:
			_trial_s += dt
			if _recent.size() >= TRIAL_FRAMES and _trial_s >= TRIAL_SECONDS:
				_settle_trial(Quality.median(_recent))
			return
		if on and dear and (not _dear_failed or _since > RETRY_SECONDS):
			_start(false, frame_ms)
			_dear_trial = true
			why = "tried off, dear"
			return
		if _recent.size() > TRIAL_FRAMES:
			_recent.remove_at(0)
		var now := Quality.median(_recent)
		_calm = _calm + dt if now < line_ms else 0.0
		_over = _over + dt if now > period_ms else 0.0
		if on and _over >= TRIAL_SECONDS and _since > RETRY_SECONDS:
			_start(false)
			why = "tried off, over the period at %.1f ms" % _before
		elif not on and (_calm >= _wait or _dear_off and _since > RETRY_SECONDS):
			_start(true)
			why = "tried on, %s" % ("calm" if _calm >= _wait else "rechecking a dear trial")

	func _start(to: bool, before := -1.0) -> void:
		_before = before if before >= 0.0 else Quality.median(_recent)
		_dear = 0
		_dear_s = 0.0
		_dear_trial = false
		on = to
		_recent.clear()
		_trial = true
		_trial_s = 0.0
		_settle = SETTLE_FRAMES

	func _settle_trial(read: float) -> void:
		_trial = false
		_calm = 0.0
		_over = 0.0
		_dear_failed = false
		_dear_off = false
		if not on and read >= _before * SAVES:
			_dear_failed = _dear_trial
			on = true
			why = "off saved nothing, %.1f ms against %.1f" % [read, _before]
			_since = 0.0
		elif not on:
			# One dear frame judged this, which a spike the map had no part in can pass: it is tried on again later.
			_dear_off = _dear_trial
			_since = 0.0
		elif read * SAVES > _before:
			on = false
			why = "on cost the frame, %.1f ms against %.1f" % [read, _before]
			_wait = minf(_wait * 2.0, CALM_SECONDS_MAX)
		_recent.clear()


## The steps one fall of the ladder took and not for a file, from the first down to the last back, and what held them.
class Spell:
	## How long the view must read no room for a step, for it to be down for that.
	const NO_ROOM_SECONDS := 1.0
	var id: int
	var from: int
	var lowest: int
	var why: String
	var seconds := 0.0
	## Seconds the way back was held, by what.
	var held := {}
	## By each step still down, the seconds since it was taken or the view last had no room for it, and since when it has not.
	var _room := {}
	var _none := {}
	## By each step taken, the most of the first, and what the view last read with it back, -1 where that is not known.
	var waited := {}
	var reads := {}
	## The steps whose reading no frames of the fall priced (`Governor._price_back`).
	var reckoned := {}

	func _init(number: int, level: int, reason: String) -> void:
		id = number
		from = level
		lowest = level
		why = reason

	func fell(steps: Array[int], to: int) -> void:
		lowest = maxi(lowest, to)
		for n in steps:
			_room[n] = 0.0
			_none[n] = 0.0
			waited[n] = waited.get(n, 0.0)
			reads[n] = -1.0

	func climbed(to: int) -> void:
		for n: int in _room.keys():
			if n >= to:
				_room.erase(n)
				_none.erase(n)

	func over() -> bool:
		return _room.is_empty()

	## `with`: by step, what the view reads with it back where its own frames priced that, in a frame that tells.
	func wait(dt: float, by: String, line: float, with: Dictionary) -> void:
		seconds += dt
		held[by] = held.get(by, 0.0) + dt
		for n: int in _room:
			_room[n] += dt
			if with.has(n):
				reads[n] = with[n]
				_none[n] = _none[n] + dt if with[n] >= line else 0.0
				if _none[n] >= NO_ROOM_SECONDS:
					_room[n] = 0.0
			waited[n] = maxf(waited[n], _room[n])

	func down() -> Array:
		return _room.keys()

	func to_json() -> Dictionary:
		var round_all := func(of: Dictionary, to: float) -> Dictionary:
			var out := {}
			for k: Variant in of:
				out[str(k)] = snappedf(of[k], to)
			return out
		return {"id": id, "from": from, "lowest": lowest, "why": why, "seconds": snappedf(seconds, 0.01), "down": down(), "held_s": round_all.call(held, 0.01),
			"waited_s": round_all.call(waited, 0.01), "reads_ms": round_all.call(reads, 0.01), "reckoned": reckoned.keys()}

	func said() -> String:
		var by := held.keys()
		by.sort_custom(func(a: String, b: String) -> bool: return held[a] > held[b])
		return "held %.1f s: %s" % [seconds, ", ".join(by.map(func(k: String) -> String: return "%.1f %s" % [held[k], k]))]


## Down at once over the cliff or the line, up after a calm spell, slower each time a step up is undone.
class Governor:
	## The Steam Frame's runtime halves the rate once the GPU nears 0.88 of the period, which this timer reads 0.3 ms under.
	const CLIFF := 0.86
	const HOT_FRAMES := 2
	## At a step such frames undid a way back to, for the session, while the average holds the line: a Steam Frame holds step 3 at 11.05 ms with no
	## refresh missed, and two frames of 12.1 in a row took it six times in 40 s.
	const JITTER_FRAMES := 4
	## Past the cliff but under this share of the budget, a step down not yet shown is not followed: the timer jitters
	## by 1 ms.
	const HOT := 1.05
	const SEVERE := 1.25
	const SETTLE_FRAMES := 3
	## A share of the period: frames this far apart on average are every other refresh, which holds a step up; one is a
	## missed refresh. Neither steps down with the timer under the line, as the CPU or the runtime held those frames.
	const HALVED := 1.5
	## At this share of the period between frames on average, a second is read with refreshes held, as is one whose first
	## frame came late. The runtime's compositor runs amid a held frame's GPU work: the timer read a median 1.3 times the
	## same view's time at the full rate.
	const HELD := 1.25
	## With refreshes held, some frames read a third dearer than the rest and the GPU's clock falls, whatever the step: judged
	## by them, a Steam Frame went ten steps down in 6 s, none of which its frames read any lower for. So a step taken then
	## waits this long after the last, twice as long each time up to BRINK_SECONDS, unless the last one's saving shows.
	const HELD_SECONDS := 2.0
	## The spikes that refreshes held past SPIKE_SECONDS, beside the second each move's average takes, count as with no room
	## for the way back: their readings tell no load from a slow clock, so the way back stays, and load that brings them again
	## and again waits the longest calm from the third.
	const HELD_SPIKES := 2
	## Of its share, what a step no move has priced is taken to cost on the way back: a Steam Frame's eight players read step 3
	## at 1.18 times step 4, which its share puts at 1.38.
	const UNPRICED := 0.5
	## The most a view reads past its own time at the full rate by the GPU's clock falling: 1.36 at the Steam Frame's most.
	const HELD_CLOCK := 1.4
	## A step a spike took is back within this.
	const RECOVERY_SECONDS := 10.0
	## Below this share of the budget the CPU held every other refresh, which a step up does not load.
	const HALVED_GPU := 0.6
	## A gap this many periods, or medians of the last GAPS gaps if longer, is a pause or stall, which restarts the
	## averages: judged, two stalls took a Steam Frame tour to the bottom.
	const PAUSE := 4.0
	const GAPS := 9
	## A share of the budget: at 0.85 the houses of demo/headset.json sat under it while the runtime halved the rate.
	const LINE := 0.8
	const AVERAGE_SECONDS := 1.0
	const CALM_SECONDS := 2.0
	const CALM_SECONDS_MAX := 64.0
	## A spike's step not fitting for this long in all is load that stays, unless a file was let in since.
	const SPIKE_SECONDS := 2.0
	## One file arriving stalled a Steam Frame's frames up to three times in a row; more in a row do not stop.
	const SPIKES := 4
	## A fall's price takes a step for what it read before the load that took it. After this many ways back to a step undone in
	## a row, since two may be stalls, it is taken to read the least they did, if that is more: a Steam Frame priced step 0 at 10.2 ms, where it read 12.1, and climbed to it every 6 s.
	const UNDONE := 3
	## A way back that stays this long holds.
	const HOLD_SECONDS := 4.0
	## A step up waits this long after a missed refresh: a hitch is often a scene changing the average has not caught.
	const MISSED_SECONDS := 1.0
	## Half the gap between the line and the Steam Frame's cliff at 0.88, the floor of an unmeasured step's cost, and what
	## one is taken to save.
	const UNMEASURED := 0.04
	## A step's measured cost is past this many times its share only as a stall's: 4x MSAA with the dearest avatar measured took 1.6.
	const PRICED := 2.0
	## A step is priced by the lower of its averages' ratio and that of the medians of this many frames: the average lags
	## a file just let in and holds a spike's frames, the median takes in load that came or went within the second.
	const PRICING_FRAMES := 25
	## A share of the line a measured cost may be out by.
	const MEASURED := 0.02
	## An average over the line by less than MEASURED steps down once it has stayed so this long: a file loading adds as much
	## for a moment, and a Quest 2 resting there misses refreshes.
	const BRINK_SECONDS := 5.0
	## A step down this soon after the step up that reached it doubles the calm needed to climb again, for the session,
	## up to REGRET_MAX across a pop, so one halved second cannot hold a headset at the bottom.
	const REGRET_SECONDS := 10.0
	const REGRET_MAX := 4.0 * CALM_SECONDS_MAX

	## 0 is full quality; each step down adds one.
	var level := 0
	var bottom: int
	var _past_cliff := 0
	var _over := 0
	var _late := false
	var _settle := 0
	var _calm := 0.0
	var _quiet := 0.0
	## How long the average has been over the line, and how long in all the step up has not fitted.
	var _brink := 0.0
	var _unfit := 0.0
	## How long the next step down in `spell` has read under the line with no way back to it.
	var _back := 0.0
	var _back_over := 0
	var _average := 0.0
	var _interval := 0.0
	var _since_up := INF
	var _calm_needed := PackedFloat32Array()
	## The step up's cost out of each level as a share of its frame (knobs cost by the pixel), -1 while unmeasured.
	var _cost := PackedFloat32Array()
	## The same as the last steady readings either side of each step say, -1 while none do: what the way back from a stall goes
	## by, its view being the one they were read in.
	var _steady_cost := PackedFloat32Array()
	## The last second that missed no refresh: its median, the level it was read at, and how long ago.
	var _steady := 0.0
	var _steady_at := -1
	var _since_steady := INF
	var _on_time := 0.0
	## By step, the ways back to it undone within HOLD_SECONDS in a row, the least they read over its price, and how many
	## times that price it is taken to read; forgotten once one holds or the longest calm undoes none.
	var _undone := PackedInt32Array()
	var _undone_least := PackedFloat32Array()
	var _doubt := PackedFloat32Array()
	var _since_undone := INF
	## The steps a way back was undone from with the average holding the line and no refresh missed.
	var _jitters := {}
	var _climbed_back := false
	## What the last climb was reckoned to add to the frame.
	var rise := 0.0
	## The dearest read at the full rate, to which the next climb read so takes a cost read with refreshes held.
	var _cost_full := PackedFloat32Array()
	var _before_held := false
	var _since_missed := INF
	var _averaged := 0.0
	var _recent := PackedFloat32Array()
	var _before_median := 0.0
	var _before := 0.0
	## The level `_before` was read at.
	var _before_at := 0
	var _took := INF
	## Milliseconds a level the last step down measured saved, for the next step of the same descent alone.
	var _saved := 0.0
	## -1 while no step is being measured.
	var _measuring := -1
	var _went_up := false
	var _sticky := PackedInt32Array()
	var _shares := PackedFloat32Array()
	var _idle := PackedInt32Array()
	var _up_from := 0
	## The level a spike took the ladder down from, climbed back to after the shortest calm from `_spike_wait()` after it; -1
	## with none.
	var _spiked_from := -1
	## The last steady reading there, 0 where there was none.
	var _spiked_ms := 0.0
	## The spikes in a row each within REGRET_SECONDS of a climb, forgotten once a climb holds twice that or two
	## minutes hold none.
	var _spikes := 0
	## What they were at the last step up.
	var _spikes_climbed := 0
	var _since_down := INF
	var _file_since := false
	## Whether the way back has fitted since the last step down: load that leaves no room for it now came after the spike.
	var _fitted := false
	## Since the last step down but one taken for a file.
	var _since_stall := INF
	## How long after the last step down another may be taken with refreshes held; 0 where none was since they were all made.
	var _held_wait := 0.0
	## The way back holds a step taken after another with refreshes held: what the way down read is no price of its steps.
	var _fell_held := false
	## How long refreshes were held with no room for the way back, since the last step up.
	var _held_s := 0.0
	var why := ""
	## The steps down and what holds them, null where none is but for a file, and the last one all back, for who takes it.
	var spell: Spell
	var spell_over: Spell
	var _falls := 0
	var _stayed := false
	## Kept across restarts.
	var _gaps := PackedFloat32Array()

	## A step up across a `sticky` level (ascending) waits the longest calm once a step down crossed it; `shares` floor
	## a step up not yet measured; `idle` levels are passed by.
	func _init(steps: int, sticky := PackedInt32Array(), start := 0, shares := PackedFloat32Array(), idle := PackedInt32Array()) -> void:
		bottom = steps
		level = start
		_calm_needed.resize(steps + 1)
		_calm_needed.fill(CALM_SECONDS)
		_cost.resize(steps + 1)
		_cost.fill(-1.0)
		_cost_full = _cost.duplicate()
		_steady_cost = _cost.duplicate()
		_undone.resize(steps + 1)
		_undone_least.resize(steps + 1)
		_undone_least.fill(INF)
		_doubt.resize(steps + 1)
		_doubt.fill(1.0)
		_sticky = sticky
		_shares = shares
		_shares.resize(steps + 1)
		_idle = idle
		for i in sticky:
			if i >= start:
				_calm_needed[i] = CALM_SECONDS_MAX

	func up(at: int) -> int:
		var to := at - 1
		while to > 0 and _idle.has(to):
			to -= 1
		return to

	## Never under the levels' `shares`, since what is in view changes it too, but on the way back from a stall.
	func cost(at: int, budget_ms: float) -> float:
		if _spiked_from >= 0 and _price_back(at) < INF:
			return _average * _price_back(at)
		var share := _share(up(at), at)
		if _cost[at] >= 0.0:
			return _average * maxf(_cost[at], share)
		return maxf(budget_ms * UNMEASURED, _average * share)

	## Prices the steps between the last steady second and this one.
	func _read_steady(dt: float, late: bool) -> void:
		_on_time = 0.0 if late else _on_time + dt
		if _on_time < AVERAGE_SECONDS:
			return
		_on_time = 0.0
		var reads := Quality.median(_recent)
		if _steady_at >= 0 and _steady_at != level and _since_steady < RECOVERY_SECONDS:
			_price_steadily(mini(level, _steady_at), maxi(level, _steady_at), _steady / reads if level > _steady_at else reads / _steady)
		_steady = reads
		_steady_at = level
		_since_steady = 0.0

	## Splits what `top` reads over `low` among the steps between.
	func _price_steadily(top: int, low: int, ratio: float) -> void:
		var whole := 0.0
		var at := low
		while at > top:
			whole += _weight(at)
			at = up(at)
		at = low
		while at > top:
			var price := pow(ratio, _weight(at) / whole) - 1.0
			# A step down that saved less than one is taken to read a dearer view.
			_steady_cost[at] = price if price >= UNMEASURED else -1.0
			at = up(at)

	## What the way back takes the step out of `at` to cost, as a share of the frame: what the fall's own frames say, or, where
	## a file let in or a turn came with the fall, what the session's last moves did or UNPRICED of its share if that is more.
	## INF where nothing tells.
	func _price_back(at: int) -> float:
		var share := _share(up(at), at)
		var price := INF
		if _steady_cost[at] >= 0.0:
			price = _steady_cost[at]
		elif _cost[at] >= 0.0 or share > 0.0:
			price = maxf(_cost[at], maxf(share * UNPRICED, UNMEASURED))
		return (1.0 + price) * _doubt[up(at)] - 1.0

	func _undo_way_back() -> void:
		_since_undone = 0.0
		_undone[level] += 1
		_undone_least[level] = minf(_undone_least[level], _average / (_before + rise) * _doubt[level])
		if _undone[level] >= UNDONE:
			_doubt[level] = maxf(_undone_least[level], 1.0)
			_spiked_from = -1

	## Its part of what a fall past several steps saves: a step without a share takes the least one is taken to cost.
	func _weight(at: int) -> float:
		return maxf(_share(up(at), at), UNMEASURED)

	func _share(from: int, to: int) -> float:
		var share := 0.0
		for i in range(from, to):
			share += _shares[i]
		return share

	## The lowest level a step down may reach while the step under way has not shown what it saves: the next pop below.
	func _unpopped() -> int:
		for i in _sticky:
			if i >= level:
				while i > level and _idle.has(i):
					i -= 1
				return i
		return bottom

	## Only the cliff or a missed refresh judges a step not yet `settled`; a frame the player does not `see` is a pause.
	func step(frame_ms: float, budget_ms: float, dt: float, settled := true, see := true) -> void:
		var dt_ms := dt * 1000.0
		var paused := dt_ms >= PAUSE * maxf(budget_ms, Quality.median(_gaps) if _gaps.size() == GAPS else 0.0)
		if see:
			_gaps.append(dt_ms)
			if _gaps.size() > GAPS:
				_gaps.remove_at(0)
		if paused or not see:
			# A hitch among held refreshes ends no spell of them.
			if not see or dt >= _held_wait:
				_held_wait = 0.0
			_restart()
			_since_steady += dt
			_wait(dt, "a pause" if see else "nothing in view", budget_ms)
			return
		_count(dt)
		_since_missed = 0.0 if dt_ms > HALVED * maxf(budget_ms, Quality.median(_gaps)) else _since_missed + dt
		if _settle > 0:
			_settle -= 1
			_wait(dt, "a first second", budget_ms)
			return
		_average = frame_ms if _average == 0.0 else _average + (frame_ms - _average) * minf(dt / AVERAGE_SECONDS, 1.0)
		_recent.append(frame_ms)
		if _recent.size() > PRICING_FRAMES:
			_recent.remove_at(0)
		_interval = dt_ms if _interval == 0.0 else _interval + (dt_ms - _interval) * minf(dt / AVERAGE_SECONDS, 1.0)
		var held := _interval > budget_ms * HELD
		_read_steady(dt, dt_ms > budget_ms * HALVED)
		var averaged := _averaged >= AVERAGE_SECONDS
		_averaged += dt
		if not averaged and _averaged >= AVERAGE_SECONDS and _measuring >= 0:
			# A step out of every other refresh reads no saving, so a measurement only raises what a step costs.
			var reads := Quality.median(_recent)
			var ratio := minf(_average / _before, reads / _before_median) if _went_up else minf(_before / _average, _before_median / reads)
			# A step past several levels takes or saves what they all cost, each its part by `shares`, or an even one without.
			var own := _share(up(_measuring), _measuring)
			var from := level if _went_up else _before_at
			var part := own / _share(from, _measuring) if own > 0.0 else 1.0 / (_measuring - from)
			if not _went_up:
				_saved = _average * (pow(ratio, 1.0 / (_measuring - _before_at)) - 1.0)
			var price := minf(pow(ratio, part) - 1.0, own * PRICED if own > 0.0 else INF)
			_cost[_measuring] = maxf(_cost[_measuring], price)
			if not _before_held and not held:
				_cost_full[_measuring] = maxf(_cost_full[_measuring], price)
				if _went_up:
					_cost[_measuring] = _cost_full[_measuring]
			# Load that reads no lower a step down than before it came is no spike, unless the known price of the way back
			# fits: a first spike's over the last frames, as it may outlast its step down and be in the average still; later
			# ones' over the average, or load that comes and goes within a second is climbed after at each lull.
			var seen := reads if _spikes == 0 else _average
			if not _went_up and not (_held_wait > 0.0 and held) and _before > 0.0 and _before <= _average and _spiked_from >= 0 and not _way_fits(_spiked_from, budget_ms, seen):
				_drop_way_back(budget_ms, seen)
			if not _went_up and _held_wait > 0.0 and _average * (1.0 + UNMEASURED * (_measuring - _before_at)) < _before:
				_held_wait = AVERAGE_SECONDS
			_measuring = -1
		var line := budget_ms * LINE
		_past_cliff = _past_cliff + 1 if frame_ms > budget_ms * CLIFF else 0
		_quiet = _quiet + dt if _average < line else 0.0
		if _quiet >= CALM_SECONDS_MAX:
			_cost[level] = -1.0
			_cost_full[level] = -1.0
		var halved := averaged and _interval > budget_ms * HALVED and _average > budget_ms * HALVED_GPU
		# The Quest 2 misses refreshes from about 0.84 of the period, short of CLIFF, so a miss among HOT_FRAMES over the
		# line steps down two; a single one does not.
		_over = _over + 1 if frame_ms > line else 0
		_late = _over > 0 and (_late or dt_ms > budget_ms * HALVED)
		var missed := _late and _over >= HOT_FRAMES
		# A miss before the last step down shows its saving, reading no lower than the frame that took it, is load the
		# ladder does not draw.
		var shown := averaged or _went_up or _measuring < 0
		missed = missed and (shown or frame_ms < _took)
		var holds := _average <= line * (1.0 + MEASURED)
		var hot := _past_cliff >= (JITTER_FRAMES if holds and _jitters.has(level) else HOT_FRAMES) and (shown or frame_ms > budget_ms * HOT)
		if averaged and not held:
			_held_wait = 0.0
		var told := not held or _since_down >= _held_wait
		hot = hot and told
		missed = missed and told
		var floor := bottom if settled and (_went_up or _measuring < 0) else _unpopped()
		# A step a spike took held under the line until then, so its cost need only fit to what MEASURED allows.
		var room := line * (1.0 + MEASURED) if _spiked_from >= 0 else line
		var fits := _average + cost(level, budget_ms) < room
		_calm = _calm + dt if settled and averaged and not halved and fits else 0.0
		if halved and _spiked_from >= 0 and not _file_since and _reads_at(_spiked_from, budget_ms, _average) >= maxf(line * (1.0 + MEASURED), _spiked_ms * HELD_CLOCK):
			if _held_s <= SPIKE_SECONDS and _held_s + dt > SPIKE_SECONDS:
				_spikes = maxi(_spikes, _spikes_climbed + HELD_SPIKES)
			_held_s += dt
		_take_up_way_back(frame_ms, dt, averaged and settled and not held, line)
		_unfit += dt if averaged and not halved and not fits else 0.0
		_fitted = _fitted or _calm >= AVERAGE_SECONDS and _spiked_from >= 0 and _way_fits(_spiked_from, budget_ms, _average)
		if _unfit > SPIKE_SECONDS and not _file_since and not _fitted and _spiked_from >= 0:
			_drop_way_back(budget_ms, _average)
		# The average steps down only while the frame still reads over the line: it lags load already gone.
		_brink = _brink + dt if _average > line else 0.0
		var over := line * (1.0 + MEASURED) if _brink < BRINK_SECONDS else line
		if (hot or missed or (settled and averaged and told and _average > over and frame_ms > line)) and level < floor:
			_fell_held = _fell_held and _spiked_from >= 0 or _held_wait > 0.0 and held
			if _since_down > 2.0 * CALM_SECONDS_MAX or _spiked_from < 0 and _since_up > 2.0 * REGRET_SECONDS:
				_spikes = 0
				_spikes_climbed = 0
			if _since_up < REGRET_SECONDS:
				_spikes += 1
			if _since_up < REGRET_SECONDS and not hot and not missed:
				_spiked_from = -1
			elif _spiked_from < 0:
				_spiked_from = level
				_spiked_ms = _steady if _steady_at == level else 0.0
			if _since_up < HOLD_SECONDS and _climbed_back and (hot or missed) and _average > 0.0:
				_undo_way_back()
				if holds and not missed and dt_ms <= budget_ms * HALVED:
					_jitters[level] = true
			var descending := _since_down < 2.0 * AVERAGE_SECONDS
			_since_down = 0.0
			_since_stall = 0.0
			_file_since = false
			_fitted = false
			_held_wait = minf(_held_wait * 2.0, BRINK_SECONDS) if held and _held_wait > 0.0 else HELD_SECONDS
			if _since_up < REGRET_SECONDS:
				for i in range(level, _up_from):
					_calm_needed[i] = minf(maxf(_calm_needed[i], CALM_SECONDS_MAX) * 2.0, REGRET_MAX) if _sticky.has(i) else minf(_calm_needed[i] * 2.0, CALM_SECONDS_MAX)
					# The steps under the last of a climb of several held.
					if not _idle.has(i + 1):
						break
			_since_up = INF
			var to := mini(level + (2 if missed or frame_ms > budget_ms * SEVERE else 1), floor)
			# A level a second took a Quest 2 turned to a meadow from the air 6 s, all over the line, to reach the step that holds.
			if settled and _averaged >= AVERAGE_SECONDS:
				var saves := _saved if descending and _saved > line * MEASURED else budget_ms * UNMEASURED
				to = maxi(to, mini(level + ceili((_average - line) / saves), mini(_unpopped(), floor)))
			while _idle.has(to) and to < floor:
				to += 1
			# A step down before the last one's second was in leaves the average from before both. An average of a stall's
			# frames alone would price the step at the stall's load.
			if shown:
				_before = 0.0 if _measuring < 0 and _averaged < AVERAGE_SECONDS / 2.0 else _average
				# A climb undone within its second, past where it began, tells nothing of the steps under that.
				_before_median = 0.0 if _measuring > 0 and _went_up and to > _up_from else Quality.median(_recent)
				_before_at = level
				_before_held = held
			for i in range(level, to):
				if _sticky.has(i):
					_calm_needed[i] = maxf(_calm_needed[i], CALM_SECONDS_MAX)
			_measuring = to
			_went_up = false
			_took = frame_ms
			var cause := "over the cliff" if hot else "missed" if missed else "average over the line"
			why = "%s, %.1f ms since the last frame, averaging %.1f ms" % [cause, dt_ms, _average]
			if spell == null:
				_falls += 1
				spell = Spell.new(_falls, level, cause)
			var steps: Array[int] = []
			var at := to
			while at > level:
				at = up(at)
				steps.append(at)
			spell.fell(steps, to)
			_move(to)
		elif level > 0 and _calm >= _climb_wait() and _since_missed >= MISSED_SECONDS:
			_before = _average
			_before_median = Quality.median(_recent)
			_before_held = held
			_measuring = level
			_went_up = true
			_up_from = level
			why = "calm for %.1f s, averaging %.1f ms" % [_calm, _average]
			var to := _climb_to(budget_ms)
			rise = _reads_at(to, budget_ms, _average) - _average
			_climbed_back = _spiked_from >= 0
			_move(to)
			_held_s = 0.0
			_spikes_climbed = _spikes
			if level <= _spiked_from:
				_spiked_from = -1
			_since_up = 0.0
			if spell != null:
				spell.climbed(level)
				if spell.over():
					spell_over = spell
					spell = null
		elif spell != null:
			var by := "the wait after a stall" if _spiked_from >= 0 and _spike_wait() < CALM_SECONDS_MAX else "a calm of %d s" % _climb_wait()
			if not settled:
				by = "a step still arriving"
			elif halved:
				by = "refreshes held"
			elif _since_missed < MISSED_SECONDS:
				by = "a missed refresh"
			elif not averaged:
				by = "a first second"
			elif not fits:
				by = "no room"
			elif _stayed:
				by = "a file measured"
			elif _calm < CALM_SECONDS:
				by = "calm"
			_wait(dt, by, budget_ms, averaged and not held and _since_missed >= MISSED_SECONDS)
		_stayed = false

	func _wait(dt: float, by: String, budget_ms: float, tells := false) -> void:
		if spell == null:
			return
		var with := {}
		if tells:
			for n: int in spell.down():
				if _reads_back(n) < INF:
					with[n] = _reads_back(n)
					if _steadily_known(n):
						spell.reckoned.erase(n)
					else:
						spell.reckoned[n] = true
		spell.wait(dt, by, budget_ms * LINE, with)

	## The next step up, or as far back to where a spike took the ladder down from as the frame holds.
	func _climb_to(budget_ms: float) -> int:
		var to := up(level)
		while _spiked_from >= 0 and _since_down >= _spike_wait() and up(to) >= _spiked_from and up(to) < to and (_way_fits(up(to), budget_ms, _average) or _fell_held and _reads_at(up(to), budget_ms, _average) < budget_ms * LINE):
			to = up(to)
		return to

	## Whether a spike took steps that are not climbed back yet, with none given to a file since.
	func owes() -> bool:
		return _spiked_from >= 0 and _since_stall < INF

	## Whether a spike took steps lately that are not climbed back yet.
	func recovering() -> bool:
		return _spiked_from >= 0 and _since_stall < RECOVERY_SECONDS

	## What stepping down to `to` takes off the frame, each step at its measured cost or, until then, its share.
	func freed(to: int) -> float:
		var reads := _average
		var at := to
		while at > level:
			reads /= 1.0 + (_cost[at] if _cost[at] >= 0.0 else _share(up(at), at))
			at = up(at)
		return _average - reads

	## Steps down until that frees `ms`, to `to` at most, for a file: climbed back from as from a spike once the frame holds
	## the file and the step.
	func give_way(ms: float, to: int) -> void:
		var at := level
		for n in range(level + 1, to + 1):
			if not _idle.has(n):
				at = n
				if freed(n) >= ms:
					break
		if at == level:
			return
		if _spiked_from < 0:
			_spiked_from = level
		_since_down = 0.0
		_since_stall = INF
		_file_since = true
		_measuring = -1
		_went_up = false
		_since_up = INF
		_move(at)

	## Whether a frame of `reads` ms fits at `to`, each step up to it at its price; not known for steps without a share.
	func _way_fits(to: int, budget_ms: float, reads: float) -> bool:
		return (_share(to, level) > 0.0 or _steadily_known(to)) and _reads_at(to, budget_ms, reads) < budget_ms * LINE * (1.0 + MEASURED)

	func _reads_back(to: int) -> float:
		var reads := _average
		var at := level
		while at > to:
			reads *= 1.0 + _price_back(at)
			at = up(at)
		return reads

	func _steadily_known(to: int) -> bool:
		var at := level
		while at > to and _steady_cost[at] >= 0.0:
			at = up(at)
		return at <= to

	func _reads_at(to: int, budget_ms: float, reads: float) -> float:
		var at := level
		while at > to:
			reads *= 1.0 + cost(at, budget_ms) / _average
			at = up(at)
		return reads

	## A spike on the way back from another leaves the way to the step it took, where that fits.
	func _drop_way_back(budget_ms: float, reads: float) -> void:
		var fell_from := _before_at
		_spiked_from = fell_from if fell_from > _spiked_from and fell_from < level and _way_fits(fell_from, budget_ms, reads) else -1
		_unfit = 0.0

	## A way back dropped for load that has since gone is taken up again once its next step back reads under the line for
	## CALM_SECONDS. Two frames in a row over it there are load that comes and goes, which the average alone hides.
	func _take_up_way_back(frame_ms: float, dt: float, reads: bool, line: float) -> void:
		var to := level
		if reads and spell != null and _spiked_from < 0:
			var down := spell.down()
			while down.has(up(to)) and _reads_back(up(to)) < line:
				to = up(to)
		_back_over = _back_over + 1 if to < level and frame_ms * _reads_back(up(level)) >= line * _average else 0
		_back = _back + dt if to < level and _back_over < HOT_FRAMES else 0.0
		if _back >= CALM_SECONDS:
			_spiked_from = to
			_spiked_ms = _reads_back(to)
			_back = 0.0
			_unfit = 0.0
			_fitted = true

	func _spike_wait() -> float:
		if _spikes > SPIKES and (_held_s > SPIKE_SECONDS or not _steadily_known(_spiked_from)):
			return CALM_SECONDS_MAX
		return CALM_SECONDS * (3.0 if _spikes > 0 else 1.0)

	func _climb_wait() -> float:
		if _spiked_from >= 0 and _since_down >= _spike_wait():
			return CALM_SECONDS
		var most := 0.0
		for i in range(up(level), level):
			most = maxf(most, _calm_needed[i])
		return most

	func _move(to: int) -> void:
		level = to
		_calm = 0.0
		_quiet = 0.0
		_restart()

	## A frame that holds more than the scene: the averages stand, those after it settle first, and calm is counted afresh.
	func pass_by() -> void:
		_calm = 0.0
		_past_cliff = 0
		_over = 0
		_late = false
		_settle = SETTLE_FRAMES

	## Passes by a frame of `dt` seconds that a file is tried in.
	func try_file(budget_ms: float, dt: float) -> void:
		pass_by()
		_count(dt)
		_wait(dt, "a file tried in view", budget_ms)

	func _count(dt: float) -> void:
		_since_up += dt
		_since_down += dt
		_since_stall += dt
		_since_steady += dt
		_since_undone += dt
		if _since_up >= HOLD_SECONDS and _since_up - dt < HOLD_SECONDS:
			for n in range(level, bottom + 1):
				_undone[n] = 0
				_undone_least[n] = INF
				_doubt[n] = 1.0
		if _since_undone >= CALM_SECONDS_MAX and _since_undone - dt < CALM_SECONDS_MAX:
			for n in bottom + 1:
				_undone[n] = mini(_undone[n], UNDONE - 1)
				_undone_least[n] = INF
				_doubt[n] = 1.0

	## Counts calm afresh, so the next frames may step down and not up.
	func stay() -> void:
		_calm = 0.0
		_stayed = true

	## A file let in fills the room a spike's step would climb back to, and gives it up when it goes.
	func let_in_file() -> void:
		_file_since = true

	func _restart() -> void:
		pass_by()
		_average = 0.0
		_recent.clear()
		_interval = 0.0
		_averaged = 0.0
		_on_time = 0.0
		_unfit = 0.0
		_back = 0.0
