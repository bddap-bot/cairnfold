# Shadow rotation check

Run `scripts/shadows.gd` on the Frame through Godot with the game's Mobile
renderer and an active OpenXR session. An unworn
headset must render rather than pause in standby; restore its runtime setting
when finished. The normal game installation need not be replaced.

From a source checkout on the headset:

```sh
CAIRNFOLD_SHADOW_OUT="$PWD/out/shadows" godot --path game --script "$PWD/scripts/shadows.gd"
```

Copy the output directory back, then run:

```sh
nix-shell --run 'python3 scripts/shadows.py out/shadows'
```

The script builds a wall, house and tree, holds the head position and
quality level fixed, and turns through nine yaw angles. A diagnostic compositor
reads both complete eye buffers before tonemapping, using the same linear-to-sRGB
conversion for every capture. It records the actual per-eye projection matrices.
The checker reprojects fixed world-space tree and roof regions into those images,
writes head-on comparison crops, and fails if their mean brightness changes by
more than 2.5/255. A brightness ceiling also rejects a sweep with the shadows
removed. Both eyes must pass; missing captures and insufficient visible coverage
are errors.

Set `CAIRNFOLD_SHADOW_BASELINE=1` to restore the previous two splits, 45 m reach,
6 m near split and 0.8 fade start in the diagnostic only. This is the negative
control: the same rendered check must fail. `CAIRNFOLD_SHADOW_SCENE=hill` captures
the hillside; `CAIRNFOLD_SHADOW_SCENE=tree` captures a close canopy at
quality step 15. Those alternate views are for visual comparison, not the
fixed-region checker.

The readback deliberately stalls to collect pixels. These runs do **not** measure
the frame budget. Use `scripts/bench.sh` without the diagnostic for performance.
The game never loads this capture code during ordinary play.

The root is view-depth selection in the engine's
[Mobile shadow shader](https://github.com/godotengine/godot/blob/4.6-stable/servers/rendering/renderer_rd/shaders/forward_mobile/scene_forward_mobile.glsl).
Map stabilization already exists in
[the directional shadow fitting code](https://github.com/godotengine/godot/blob/4.6-stable/servers/rendering/renderer_scene_cull.cpp).
One 256 m map has no transition in the garden, but its fit sphere has a 436 m radius:
21 cm texels, a 25 cm normal bias (1.2 texels) and a 36 cm depth bias (0.04 % of the
892 m depth range, times the blur), so rocks a few metres away cast no shadow and lose
their own shade. Lower biases bring acne before the rocks return. The engine's
`rendering/lights_and_shadows/directional_shadow/split_by_distance` selects cascades and
fades by the distance from the eye, which turning the head does not change, so `Look`
adds cascades out to 4, 12 and 40 m (`Look.SHADOW_SPLITS`), the nearest fine enough that a
wall's shadow across a cart's floor at arm's length shows no stair steps; a stock engine
keeps the single map. The engine reads each hard shadow with several bilinear compares: at a light's
blur of one, four tiling a box with the blur its half-width in texels; past 1.25, nine laying a
5x5-texel tent, each offset in depth along the receiver's slope so a tilted face does not shade
itself. The offset only goes towards the light, and at most 0.003 of its cascade's depth: a
hillside facet nearly edge-on to the sun has a plane that, within the tent's reach, runs far under
the next facet one way and far over the ridge that shades it the other. Followed all the way it
draws dark bands across sunlit slopes and pale triangles in shaded ones. An edge a few degrees off
the map's grid steps one texel every dozen, and four compares leave that step as a tooth, about a
pixel deep on a floor at arm's length and several on a wall the sun grazes; the tent spans it. The
slope is a plane's, so a flat stone whose receiver bends shows thin dark dashes where its mesh's
triangles meet. The engine therefore takes it before the normal bias, which turns with a rounded
stone's normals, and the stone shader brings a bulge back to its face's plane as it lifts a hollow
out to it. Only the ladder's top step draws the nine (`Quality.Step.soft_shadows`,
`Look.SHADOW_BLUR_SOFT`), as a pipeline variant of its own, since a branch on the blur cost the
four an eighth more. On a Quest 2 that step, which also draws the reflections, takes 37 ms of GPU
time a frame on open meadow against 22 for the step below, 72 against 46 before a stone gable, and
88 to 93 against 60 above a village (`demo/soft-shadows.json`). The stone shader lifts a point on a
sunward face a few centimetres past its own box (`FACE_CLEAR`), whose depth the near cascades'
small bias does not clear.

## Flicker in a headset

Each second of a session log carries `eye_fov_spread_deg`: the widest change of any
edge of either eye's frustum within that second. The engine fits the sun's
stabilized shadow map to the eyes' combined frustum every frame, so the map holds
still only while the frusta do; a nonzero spread in the seconds around a flicker
names the runtime's projection as its input. A desktop camera holding the same
place, time of day and quality step, turned in 0.15° and 0.5° steps or moved in
3 mm to 2 cm steps, keeps every static shadow unchanged frame to frame. So do a
camera preview re-rendering the shadow every third frame and the governor's step
logged per second (its highest), which stays on a shadowed step through such a
report.

## A photo's sun

A photo is lit by its own sun (`Look.photo_sun`, four blended splits), which no
other view sees. Its pipelines compile on worker threads when a photo first
needs them. `PhotoTool` draws at preview size, in a view of its own and with
`draw_finest`, until every visible and shadow pass is ready, then draws at full
size, under the player's cover (docs/design.md), before reading the pixels.
The viewport's skipped-draw count is checked only after a new frame has drawn;
a viewport that did not render is not ready. Play continues during these awaits.
