# Direction: look, sound and feel

A warm garden in a wide, soft valley. What is under your hands is close, warm and touchable; what is far dissolves into
blue, luminous air. A build is the brightest, warmest thing in the view, and everything else is there to make a
player want to stand still beside it.

A change that breaks a rule changes this page.

## Look

1. **Light has two colours.** The sun is gold and the shade is blue, but never grey and never black. Stone is honey, and
   the meadow throws warm light up into shaded walls (`ground_tint` in `sky.gdshader`), so a build is warm on its dark side too. At dusk and at night the ground still reads:
   the contrast curve eases as the light sinks (`Look.DARK_CONTRAST`), so nobody builds in a black field.
   The first and last hours are the best of the day: gold round the sun, blue overhead, and between them air brighter than
   either (`sky.gdshader`), never the grey the two would mix to.
2. **Distance is colour, not fog.** Three ranges of smooth, folded fells stand one behind another, each closer to the
   sky's own blue (`Mountains.RANGES`, `far_air` in `horizon.gdshaderinc`). No crags and nothing looming: the horizon
   stays low, and most of the view is sky with heaped, sunlit clouds. Mist is white, and takes the sky with it.
3. **There is somewhere to walk.** Ahead of the first view the hills open onto a lake with a ruined tower on its islet,
   its window lit at night, and the sun sets over the water (`Terrain.SHORES`). Everywhere else hills hold the meadow in.
4. **One soft ground.** The meadow is a sward, drawn into the ground as a mat of blades (`turf.png`), lush in one swathe of
   the valley and bleached in the next (`FloraLayout.dryness`), so the land shows its shape, with low tufts of its own colour near the eye. Nothing in the grass asks to be
   looked at but its flowers, which grow in drifts of one colour with open grass between them. Near the eye taller blades
   stand in tussocks with mown sward between, never one by one.
   Gusts lay it in bands of light.
   A worn path is pebbled earth that the grass closes on in a ragged edge. Snow lies on it all in drifts, white on their
   crests and blue in their hollows.
5. **Trees, not lumps.** A tree is a trunk that flares into its roots, boughs that carry it, and clumps of leaves that
   stand apart on them: light and warm at the top, dark and cool beneath, with sky between. A clump is puffs and hollows,
   never smooth, and it glows where it is thin and the sun is behind it. Everything that has leaves wears one painted mat
   of them (`leaves.png`), and its edge is leaves: a crown comes apart leaf by leaf near the eye, and ivy lies on its wall
   as a cut of the same mat (`plant.gdshaderinc`, `ivy.gdshader`). No leaf is modelled: they read as scraps of paper.
   Trees stand in groves of a kind, most of them green; a grove in pale blossom is the one the eye goes to.
6. **Everything stands on the ground.** Where a headset is too busy to draw the sun's shadows, builds and trees lay a
   soft one worked out off the frame (`Bounce.shadows`), and a wall darkens toward the soil
   (`WallLayout.footed`). Nothing floats.
7. **Detail is for the hand, calm is for the eye.** Texture shows at arm's length and melts with distance. What a thing
   is made of melts last: joints ease into their stones and rows, which stay, each stone and tile its own colour
   (`Wall.FAR_DRAWN`). A drawn stone has a modelled one's mortar and rounded corners, a drawn tile its firing and its
   round nose, so the line where one begins is faint. Stone near the hand is rough, and a low sun finds it. Nothing far away sparkles, crawls or bands.
8. **People and small things belong here.** A friend with no avatar of their own is a storybook figure, a round face over
   a gown in their colour that sways as they walk, in boots that meet the ground (`scripts/avatars.gd`). What stands by a
   door is made of the same few pieces as the walls and still is the thing it is: a box of flowers holds flowers (`WallLayout.bloom`).

## Sound

1. **One valley.** What a hand strikes in the garden is answered by the same soft air, and birds by the far slopes
   (`outdoors` in `scripts/compose.py`). The lake laps at its shores, so a walk there is heard before it ends, and
   leaves rustle in the nearest crown; a tree bare for winter is silent. A hand's
   own small sounds (the wheel, a page) stay close and dry.
2. **Building is in tune.** Stones and timber ring on notes both musical motifs share (`STONE_NOTES`, `WOOD_NOTES`), so a wall going up plays
   along with the music, whatever order it is laid in. What is brushed on, a path or flowers, is quieter than what is
   set down: a long stroke is a murmur, not a churn.
3. **Warm and low.** Highs roll off from 1.7 kHz for a hand's own small sounds, 3.2 kHz for a stone laid and 3.6 kHz for
   a bird; no drone, no alarm.

## Feel

1. **A thing set down settles**: a wall or a flight ends in a sound with a body and a pulse with a second beat, never a
   click alone.
2. **Continuous work is a texture under the hand, not a buzz**: light ticks, thinned (`every` in `Cues.TABLE`).
3. **The view never lurches.** Nothing in the look moves the ground, the horizon or the head.

## How to spend

A look is paid for on the Quest 2, and the first question of any addition is what it lets us delete. A texture the
ground already samples is cheaper than geometry standing on it; light worked out off the frame is cheaper than a pass;
a smooth hill is cheaper than a crag. No switches: there is one look.
