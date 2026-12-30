# Direction: look, sound and feel

A warm garden in a wide, soft valley. What is under your hands is close, warm and touchable; what is far dissolves into
blue, luminous air. A build is the brightest, warmest thing in the view, and everything else is there to make a
player want to stand still beside it.

A change that breaks a rule changes this page.

## Look

1. **Light has two colours.** The sun is gold and the shade is blue, but never grey and never black. The meadow throws
   warm light up into shaded walls (`ground_tint` in `sky.gdshader`). At dusk and at night the ground still reads:
   the contrast curve eases as the light sinks (`Look.DARK_CONTRAST`), so nobody builds in a black field.
2. **Distance is colour, not fog.** Three ranges of smooth, folded fells stand one behind another, each closer to the
   sky's own blue (`Mountains.RANGES`, `far_air` in `horizon.gdshaderinc`). No crags and nothing looming: the horizon
   stays low, and most of the view is sky with heaped, sunlit clouds.
3. **One soft ground.** The meadow is a sward, drawn into the ground as a mat of blades (`turf.png`), with low tufts
   standing out of it near the eye. Its greens drift into one another over metres. Flowers grow in drifts of one colour
   with open grass between them, not as confetti.
4. **Leaves, not lumps.** A crown is a round, soft mass with leaves drawn over it (`leaves.png`).
5. **Everything stands on the ground.** Where a headset is too busy to draw the sun's shadows, builds and trees lay a
   soft one worked out off the frame (`Bounce.shadows`). Nothing floats.
6. **Detail is for the hand, calm is for the eye.** Texture shows at arm's length and melts with distance. Nothing far
   away sparkles, crawls or bands.

## Sound

1. **One valley.** What a hand strikes in the garden is answered by the same soft air, and birds by the far slopes
   (`outdoors` in `scripts/compose.py`). A hand's own small sounds (the wheel, a page) stay close and dry.
2. **Building is in tune.** Stones and timber ring on notes both musical motifs share (`STONE_NOTES`, `WOOD_NOTES`), so a wall going up plays along
   with the music, whatever order it is laid in.
3. **Warm and low.** Highs roll off from 1.7 kHz for a hand's own small sounds, 3.2 kHz for a stone laid and 3.6 kHz for a bird; no drone, no alarm.

## Feel

1. **A thing set down settles**: a wall or a flight ends in a sound with a body and a pulse with a second beat, never a
   click alone.
2. **Continuous work is a texture under the hand, not a buzz**: light ticks, thinned (`every` in `Cues.TABLE`).
3. **The view never lurches.** Nothing in the look moves the ground, the horizon or the head.

## How to spend

A look is paid for on the Quest 2, and the first question of any addition is what it lets us delete. A texture the
ground already samples is cheaper than geometry standing on it; light worked out off the frame is cheaper than a pass;
a smooth hill is cheaper than a crag. No switches: there is one look.
