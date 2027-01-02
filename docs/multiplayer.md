# Co-op

Directive (verbatim): "It's probably a multiplayer game. What do you think we can do about that"

Directive (verbatim): "Maybe we uh, target VR avatars and then we... We build the game with some very simple ones and then... That gives us the option to... Let users load their own later"

Several people build one garden together and see each other's heads and hands. The first
increment works on a local network (a Steam Frame and a Quest 2 in one house). Play over the
internet comes next and uses the same protocol.

## The garden is a command log

Every finished edit is a **build command**: a small dictionary of plain values. `wall`
carries the walls a stroke built, `take` removes builds of one table (`of`) by id, with whatever stands on them, and `reshape` changes a build
named by its table in the garden (`of`) and id: a wall's height, top, gable ends, openings, fittings, ruins, roof or paint
(its colours), stairs' railings or paint, or a boulder's scale, paint or stone style. `path` lays a path, `plant` grows a
paint stroke or a tree, `show` hides or restores plants, `heights` sets an area of
ground, `ponds` puts a pond at its level by the grid point it fills from (from a player, one; from the
host, undoing or rebuilding, any, and it may take ponds out, as a `heights` from the host may too), and
`season` sets the garden's season. `easel` sets an easel up (from the host, with the strokes on its canvas and its oil
palette); `paint` adds a stroke to its canvas, or with `palette` to its oil palette's board, `unpaint` takes the last
one off, and `sheet` sets its canvas's strokes whole (a player's only ever a fresh, empty sheet). `boulder` sets down a boulder grown from its seed, at its scale. `wipe` takes the garden back to bare meadow, and
`garden` (only ever the undo of a wipe) rebuilds it from the snapshot the wipe took. `batch` carries several takings (`take`, `reshape`, `show`) of different things, applied in order as one step: a delete stroke across many things is
one undo, and its inverse is the batch of their inverses. `World` (game/src/world.gd) applies them, and nothing else changes the garden.
`sky` sets where the sun stands, sent once the sky tool lets the sky go; it is not an edit, so it
goes on nobody's undo stack, and a wipe leaves it be.
Every machine applies the same commands in the same order, so every copy of the garden
comes out the same. A ponds or ground command whose water fills again over many grid points has that worked
out on another thread first (`Refill`), and the commands after it wait behind it, on every machine alike.

- **The host orders the commands.** A tool sends its command to the host
  (`World.submit`). The host checks it, stamps it with its author and the next sequence
  number, applies it and broadcasts it. Everyone else applies what the host broadcasts,
  in that order. The host assigns every id. A stroke's walls take ids from the command's
  sequence number, so one stroke that builds several walls is still one step.
- **Live feedback stays on your own machine.** While you draw a wall, pull its height,
  paint, lay a path or raise the ground, only your machine shows it. That **ghost** stays
  until the command comes back, the host turns it down, or the garden is swapped. Then
  `World` calls the `done` the tool submitted with, and the ghost gives way to the real
  thing. Painted ghosts grow in pools of their own, so the garden's plant pools fill in
  command order on every machine.
- **Commands carry results, not gestures.** A wall carries its points, height, openings,
  top, roof and the ids of the builds it stands on. A ground edit carries the heights it leaves. A paint stroke carries its
  random seed and its brush dabs, from which every machine grows the same plants, and it
  records which plants fell on a path when it grew, so a garden rebuilt later grows the
  same ones. Its plants grow over the frames after it applies, a share a frame, so a
  stroke of thousands costs no frame; a command on plants or on the ground's heights
  grows them whole first, so every machine still fills its pools in command order.
  A command runs from tens of bytes to a few kilobytes and is sent once per
  gesture, so networking costs no frame time.
  Openings are one packed list of `(arc length, click height, style, size)`: a low
  click is a door, a higher click a window, and the archway is a door style.
  They share placement, removal, undo and the fitting count limit.
- **Derived things are derived everywhere.** How builds meet (what of one lies inside another, how
  high a storey stands on the house under it) is worked out from the walls standing on every machine.
  The arches a path opens in a wall are not
  stored. Each machine works them out from the walls and paths standing, taking paths in
  id order, whenever either changes. They therefore come and go with the path, in any
  order and on every machine.
- **One schema checks every command.** `Commands.clean` keeps only the fields an op
  defines and checks each field's type and range against what a tool can make. That
  covers counts, finite values, staying on the map, and edits of things that still
  exist. Anything else becomes nothing. The host runs it on every proposal, and every
  machine runs it on everything the host sends. The host also limits each player to 20
  commands a second, in bursts of up to 60. A device on the network can therefore not
  wedge or corrupt anyone's garden.
- **Applying returns the inverse.** `World._apply` returns the command that would take
  its command back: `reshape height 2.6` for `reshape height 4.2`, `take` for `wall`,
  the old heights for `heights`. The host keeps these for undo; nobody else needs them.
- **Single player is the same game with nobody connected.** Every instance starts as a
  host with no one else on it and runs the one code path above; its broadcasts reach
  nobody. There is no single-player branch.

### Late joiners

The garden is data (`World.state`), so the host can describe it as a short list of
commands that rebuild it from an empty meadow:
- the ground, if it was ever shaped, and each pond's level
- each build (`Commands.PUTS`)
- each plant group, in the order it was planted, with the plants since hidden
- the season, the sky and the weather, each if it was changed

A joiner clears its own garden, applies that snapshot, and then applies the log from the
snapshot's sequence number on. ENet delivers reliable messages in order, so nothing
broadcast after the snapshot can overtake it. While you visit, your own garden waits in
memory as a snapshot and comes back when you leave or the host goes away. Undo history
stays with the garden it belongs to: visiting starts fresh, and so does coming home.
Either swap (`World.swap`) waits in the command queue until the player's view has faded to black, rebuilds there,
and sets the player down on open ground at the spawn point, or the nearest open ground to it, before the view fades
in: nobody sees the jump or the frame the rebuild holds, and nobody arrives inside a build.

The same snapshot keeps your garden between sessions: the host writes it to disk after a
command changes its garden, at most once every `World.KEEP_EVERY` seconds, and loads it at start. A player visiting writes nothing, so a visit never
overwrites their own garden.

## Undo and redo: your own steps, never someone else's

The host keeps an undo stack and a redo stack for each player. Undo takes back **your
most recent step that nobody else has touched since**. If another player has since built
on your latest step, the step is dropped and the undo moves on to your next one. That
covers raising the wall you drew, removing the tree you planted, or reshaping ground in
the same patch. Redo puts back your most recent undone step on the same condition; a
redo of a step someone has since built on does nothing.

The other options and why not:
- **One shared stack.** Your undo would take back whatever a friend did last, possibly
  across the garden, which feels like the game breaking.
- **Undo your steps regardless.** Undoing your wall after a friend arched it would throw
  their work away.

"Your own, unless built on" keeps every tap about what you made, and it never destroys
another player's later work. A player alone sees plain single-player history, since
nobody else ever builds on their steps.

The host tracks, for each thing in the garden, which player last changed it and at which
sequence number. A thing is a build, a pond, a plant group, an 8 m patch of ground, an
8 m patch of the meadow's own plants, or the season. A step is still yours if every other player's last
change to everything it touched came before it. A wipe touches everything: anyone's later change stands on it, it stands on
every earlier step of the others, and a wipe dropped from your undo takes your older steps with it, since
the garden they changed is gone. Any player may wipe the garden; the host applies it like any other command. A wipe
takes the builds in one frame and the plants, water and ground in the next, and the commands after it wait for both. A garden
put back by an undo, or opened, is laid over the frames after that, and the commands after it wait until it is whole. The host does not track one kind of
dependency: things standing on each other. If you undo a ground edit, a wall a friend
later built on that patch settles onto the restored ground.

## Avatars

Directive (verbatim): "Yes please" (the answer to building loading your own VRM).

Players appear as avatars: a creator's VRChat avatar or a **VRM**. VRM is the open VR avatar standard: a glTF 2.0
file with a humanoid bone map. Every avatar runs on the Avatar Workshop evaluation core (see "Shared avatar
runtime"). `AvatarModel.read` takes the model file Avatar Workshop's Unity exporter writes of a VRChat avatar, or a
VRM 1.0 or 0.x file, which the core's importer maps into the same model: its humanoid, its spring bones as PhysBones,
its bone look-at as eye rotations and its expressions. Godot's glTF importer builds a model's scene once per file
(`AvatarScene.pack`), and every avatar wearing it gets its own evaluator, which plays its animator and runs its
PhysBones, constraints and contacts each frame; the game places only the bones it tracks or solves
(`Avatar.evaluate`).

- **Built-in avatars** (`game/avatars/*.vrm`) are generated by `scripts/avatars.gd` in
  Cairnfold's look: a pebble in a knitted hat, an acorn and a hooded figure. Each has a round head with
  eyes on VRM eye bones, mittens, boots and a gown to its ankles that hangs from the chest and sways on the legs, some
  two thousand triangles, with a three-link cloth tassel beside the head.
  Surfaces whose material is named `tint…` take the player's colour. Each file is read
  once at start; every avatar of it shares its meshes.
- **Pose.** The head follows the tracked headset and the hands follow the
  controllers, pointing where the controller points with the palm inward; the rest is
  solved from those three, and every player solves it alike from the same streamed poses,
  so the network carries no body. The body hangs from where a person's neck turns the head (`Torso.NECK`, under
  and behind the eyes), so a head looked down or up moves the eyes and leaves the body standing, wherever a file
  puts its head bone. It faces between the hands while both are held out within an arm's reach, and otherwise
  stays as it was, turning with the head once the head has turned further than a neck turns. Where a file puts
  the eyes farther ahead of the shoulders than a person's stand (`Avatar.SHOULDERS_BEHIND`), the body
  stands forward under the view until its shoulders are where the wearer's are, so its arms reach the
  wearer's hands, and its drawn face stands that much ahead of the wearer's own; the spine bends forward about the
  shoulders as the head looks down and as it crouches, so the hips go back while the shoulders stay where the
  wearer's are, and the neck turns to meet the head. The feet stand
  planted on the floor (`Rig.floor_under`: the ground, or anything built on it) and step
  one at a time (`Gait`): when the centre of mass, taken between the upright body's hips
  and head, leaves the soles of the planted feet seen from above, or else when a foot is
  left more than a third of a leg from its place under the body, beyond the leg's reach,
  or turned 40 degrees from it. A step lands under the centre of mass, ahead by how fast the body moves, and a move
  too far to walk, a teleport, sets both feet down at once; with no floor in reach the legs
  hang. Each leg and each arm is the one bend of its two bones that joins its root to its
  end: a knee forward over its foot, an elbow down, out and a little back. A leg stretches
  a few percent to keep its foot down; a planted foot then turns at the ankle so its toes rest on the ground
  under them, onto tiptoe where the leg still falls short, and a hand beyond reach leaves the arm straight
  toward it.
- **Size.** An avatar is drawn at its own size and proportions whoever wears it, and the
  wearer is fitted to it. Directive (verbatim): "I think our fitting of x height
  players to y height avatars needs some thought, to prevent avatars from squishing or
  stretching to fit the player. The player's experience should change depending on the
  avatar's height." The world's scale (`XROrigin3D.world_scale`) makes the wearer
  `Rig.fit` times their own size, the avatar's eye height over theirs: head, hands, hand
  joints and the distance between the eyes all scale, so in a short avatar they see from
  its eyes and reach as far as its arms while the garden looms larger, and in a tall one
  the reverse. Standing, their eyes are the avatar's, so its feet meet the floor, and
  others see it at its true size from the poses they already receive. `Stature` measures
  the wearer's own eye height as they play, as their eyes would stand with the head level: the highest the eyes
  have stood through any three seconds, so standing up counts as soon as it is held, while a jump or a moment on
  tiptoe does not and crouching after leaves it alone. Until a minute is measured it is at least the typical
  `Rig.EYE`, so a wearer who starts seated or kneeling is not fitted as a short one, while someone seated throughout
  stands as tall as the avatar. Another avatar's fit comes behind a fade, as a
  teleport does: the world never grows in view. The measure settling refits the wearer
  only at their next teleport, so one who stands up after starting low never sees the
  view go black. Each fade and each change of scale is a Metrics note naming why and the
  scales either side. On a flat screen the eyes stand at the avatar's eye height.
- **Lying and sitting.** A player lying down or sitting is shown in a recorded human
  pose: on the back, on either side (one recording and its mirror), on the front,
  on the front propped on the elbows with the head up, sitting on the ground with the
  hands forward or leaning back on them, or sitting on a ledge (a stair, a floor's or
  a roof's edge) with the feet on lower ground. Each is one frame of a CMU
  motion-capture trial (`LICENSE-CMU`), or for the elbows a MakeHuman Community pose
  (`LICENSE-MakeHuman`), converted by
  `scripts/mocap.gd` into each humanoid bone's turn from the recording's T-pose
  (MakeHuman's lowered arms turned level), so
  every avatar, built-in or a player's own, takes the same turns from its own
  T-pose. `Posture` (game/src/posture.gd) picks the pose from the head and both hands
  over what is under them: the eyes' height over the support behind them, whether the
  support drops ahead of an upright head, which way is up as the eyes see it, and each
  hand's place as the eyes see it and its height. The nearest recorded pose wins once
  it has been nearer than the shown one by a margin for 0.4 s, then blends in over
  0.6 s. A lying or sitting body keeps its heading while the head turns up to 50
  degrees from where the recording's looked, then turns after it. The head and hands
  stay exactly where they are tracked: the body is moved so its neck carries the
  head, and the arms reach to the hands as standing, the elbows pointing as the
  recording's upper arms do. Three trackers cannot tell sitting on the ground from
  crouching or kneeling, so an upright head 1 m or more over its support stands,
  whatever the hands do, and a head lowered for a moment to work the ground keeps
  standing; only a head held low sits. Propped on the elbows, the head looks ahead at
  half a metre, the hands read under the chin; face down on the front, it is low and
  looks at the ground. The figures on the inventory wheel always stand. `scripts/poses.sh`
  captures a guest's avatar in each pose as a host sees it, the tracked head and
  hands drawn as markers.
- **Gaze.** Every avatar, built-in or a player's own, points its eyes through one path,
  its descriptor's eye bones: each eye turns toward where the player looks, as far as the descriptor's rotations
  for looking left, right, up and down allow. A model without eye bones there keeps its eyes still. Where the eyes look
  comes from the player: on a headset that tracks eyes (`XR_EXT_eye_gaze_interaction`,
  the Steam Frame) the tracked gaze, held through a blink; on one that does not (the
  Quests) or on a flat screen, ahead of the head, or at the nearest other player's face
  within 30 degrees of ahead and 4 m. The player's own game steadies the look before
  sending it: slowly for small movements, so tracking noise does not jitter the eyes, and
  faster the further it lags, so a glance lands in a few frames instead of drifting. Avatar
  body motion prefers human-made recordings to invented poses. A flat-screen player waves
  with CMU mocap trial 141_16 (see `LICENSE-CMU`); its recorded hands travel
  through the same Session poses as tracked VR hands.
- **Your own avatars.** Every `.vrm` or `.glb` in the game's `avatars` folder that reads as an
  avatar within the limits is yours to wear
  (`~/.local/share/godot/app_userdata/Cairnfold/avatars` on Linux and the Frame,
  `%APPDATA%\Godot\app_userdata\Cairnfold\avatars` on Windows). The game creates
  the folder and looks at it every two seconds, reading only files that are new or
  changed, one at a time: the newest whole, to wear, then each one's figure for the wheel, heaviest first, since a
  read needs memory by its file's size and every figure read holds some. Dropping a file in puts it on within a few
  seconds, mid-session included; removing the one worn brings the built-in avatar back.
  The inventory wheel's avatars branch holds the built-in figures and a slot per file,
  in file-name order. A creator's lighter avatar for headsets that cannot draw theirs whole goes beside it as
  `name.fallback.glb` or `name.fallback.vrm` (`Avatar.FALLBACK`): it travels with the file and is drawn in its place
  where the headroom takes it and not the file ("People past the headset" in design.md), and is no slot of its own.
  Each slot's figure holds its textures in at most 4 MiB, mipmaps included
  (`Avatar.FIGURE_TEXTURE_BYTES`), and only the file worn is read whole, so a file in the folder costs
  its figure's meshes, not its textures. A slot chosen whose file the memory then available does not read whole is worn as its
  figure.
  On a Quest the folder is
  `/sdcard/Android/data/io.github.bddapbot.cairnfold/files/avatars`, the one place
  there that both the game and `adb push` or a file manager reach.
- **Expression menu.** An avatar with a menu adds two slots to the inventory wheel's people group: its menu, a
  wand, and a curled arrow that resets it (`Hand.inventory`). Reaching into the wand opens the menu in the wheel with
  its own control names and icons, a green dot on each toggle or button that is on (`AvatarMenu`). Releasing B/Y on
  a toggle flips it and on a button holds it for one frame. Reaching into a submenu opens its wheel, its parameter set
  while inside it and cleared on leaving; a level opened under the reach takes nothing until the reach comes back to
  its centre. Reaching a puppet opens a dial: release B/Y to free the thumb, then a radial follows the wrist's twist
  from its value and a two- or four-axis puppet the right thumbstick; pressing B/Y again returns to its wheel. The
  trigger goes back one level, and closes the menu from its top. Releasing B/Y on the arrow returns the avatar to its
  creator's defaults and forgets its saved values. Parameters marked saved are kept per avatar (`ExpressionStore`,
  `user://expressions.json`, read and written on workers) and restored when it is worn again.
- **From Unity.** A VRChat avatar is worn as the model file Avatar Workshop's Unity exporter writes in the avatar's
  own Unity project. Its menu, parameters, animator, PhysBones, constraints and contacts run in the core as the model
  holds them, and its materials draw from their records ("Materials"). The avatars folder reads no Godot scene,
  since a worn file travels to everyone met and a scene can run code.
  `tests/test_private_avatars.gd` reads and wears a private corpus of exported models that never enters this
  repository, and says it checked nothing where that corpus is absent. `scripts/avatar_run.gd` runs a model as the
  game opens an avatar under the core's reference script (avatar-core's `run` example, whose run of Avatar
  Workshop's fixture `scripts/avatar_core.sh reference` prints), and `scripts/avatar_traces.py CORE_RUN GAME_RUN`
  holds the game's animator parameters, layer states and node poses against the core's own on every frame:
  `godot4 --headless --path game --script ../scripts/avatar_run.gd -- CORE_RUN MODEL OUT`, then
  `scripts/avatar_traces.py CORE_RUN OUT`. `tests/test_avatar_traces.py` runs the pair on the fixture.
- **Seeing yourself.** The body uses the photo layer, so a camera sees the whole avatar
  while the wearer sees the meshes only its PhysBones move, such as the built-ins'
  tassels. PhysBones stay posed and simulated even without a
  camera. Hands push chains aside and empty hands can grip a nearby bone, as each PhysBone
  allows; a held implement retains its own controls.
- **Sending it.** The file goes once, reliably, to every player you meet, and again
  whenever it changes. It travels on its own ENet channel, so build commands never
  wait behind it. A receiver reads it on a worker thread, so a file that takes a
  second or two to read costs no frame, and shows your built-in avatar until then.
  Players wearing the same file share one scene. A creator's fallback travels appended to the file, each a glTF binary
  whose header gives its length (`Avatar.split`); a receiver reads the file first, within the player's share of
  texture memory, then the fallback within what the file leaves of it, though never less than a wheel figure's
  (`Avatar.FIGURE_TEXTURE_BYTES`), and where the file is not read its fallback stands for it. A file is dropped if it is over the
  size limit or does not read as an avatar with hips, a head and both hands on one skeleton.
- **Limits.** `Avatar.read` reads every file the same way, the player's own before
  it is sent. Every device reads one within the floors: 100 MiB with its creator's fallback, 16 MiB of it JSON, 256
  images, none wider than a 4096 px square, a million vertices, and blend shapes over
  twelve million in all, counting for each part of a mesh no more vertices than it has indices. A device
  with the memory reads one past them (below), so players whose devices read a file see the same avatar, and the rest see its player as a
  built-in. A file is refused with an image wider than `Avatar.MAX_IMAGE_SIDE` (16383 px, the
  widest WebP image) or a mesh of more materials than Godot's renderer draws of one mesh (256). A file of more
  than `Avatar.MAX_DECODE_PIXELS` (4.3 Gpx) is refused on any device, for the time a small one could hold the reader. Every triangle and blend shape it keeps is as the
  author made them, and Godot plays none of its animations: the core's animator does.
  Its images are mipmapped and shrink alike, by halves, only until they fit the memory the device had available as the
  game started above 1.7 GB, shared
  among the session's seven other players (`Avatar.texture_budget`), measured from the images' headers before any
  is decoded: on a Quest 2 with about 2 GB available at launch a heavy avatar's 4096 px texture is held at 2048, on
  a desktop the same file at full size. A file past any floor is read only where the memory available, less what
  reads in progress reserve, holds what the read needs with 512 MiB to spare: an
  estimate (`Avatar.needs`) from the file's header, checked from its length before its bytes are taken, from its
  JSON's before that is parsed and whole before any image decodes, and reserved until the read ends. `Avatar.READ_*`
  price its bytes, its JSON's, its textures' as the device will hold them, its widest image's pixels, its vertices
  and those of its blend shapes. They were fitted to the peaks `scripts/read_peaks.py` measures on a desktop over the
  eight corpus avatars, at 500 MB of textures (a Steam Frame's share) and 4096 MB (a desktop's), drawn in software so
  that what the graphics card holds counts as it does on a headset. The highest peak of each file was 45
  to 73 % of its estimate. A read holds the file's bytes once, one decoded image at a time, and every mesh's arrays until
  each is given to the renderer: reading corpus 6 (43 MB) takes a Quest 2 0.18 to 0.23 GB of resident and swapped memory at its
  peak.
  On a Quest 2 with no check on wide images, reads
  decoding one 10496 px square (441 MB) fell from 0.84-0.91 GB available to lows of 0.11-0.15 GB with frames of up
  to 112 ms, and reads decoding one 12544 px square (629 MB) to 0-36 MB with frames of up to 1.3 s, the low-memory
  killer taking the XR runtime in one of three runs. In game a Quest 2 had 120 to 309 MB
  available as it read, under the 512 MiB to spare, so it draws the player of a file past a floor as a built-in.
  On a Quest 2, seven figures each reading their own copy of a heavy
  avatar with one 4096 px base colour texture in `demo/avatar-chain-cost.json` peak at 4.9 GB of the game's resident
  and swapped memory with 8.4 million base colour texels each against 3.9 GB at 1024 px, the renderer's textures
  at 1.35 GB against 0.54; at 12.6 million texels they peak at 5.23 GB, the system thrashes and its shell takes the
  display, and at 16.8 million it kills the game while they load; the floor leaves each of the seven about the
  8.4 million that held. Neither the texels nor anisotropic sampling moved the scene's GPU time by more than 0.1 ms
  in any phase. Two Quest 2 runs reading one 94 MiB avatar took 8.7 s on a worker each and fell from 2.55 and
  1.66 GB available to lows of 0.72 and 0.49 GB, the low-memory killer taking background apps but never the game,
  which sets the 100 MiB floor. The pixels a read decodes cost it time: on a Quest 2, three reads of a corpus avatar
  decoding 79 Mpx took 10 s on a worker and three of one decoding 210 Mpx took 22 s, each with its widest image left
  undecoded; their lows of 0.55 to 0.73 GB available did not fall with the pixels, and their median
  frame was that of frames with no read. 13 of their 19 late frames over 102 s fell in one second each of two runs, as
  the low-memory killer took cached processes. A heavy mesh is its
  author's cost to carry; the reader edits none. The quality ladder already changes how much
  of the scene draws; avatars need no setting of their own.
- **Skinned bodies.** A model's scene (`AvatarScene.pack`) is skinned meshes over its skeletons, the skins' weights,
  inverse binds and blend shapes as the file has them; the model carries the rest: each humanoid bone, all on one
  skeleton, the descriptor's view position, where the eyes sit, and its eye rotations, its PhysBones and its menu. A
  pose moves the hips, spine, chest, upper chest,
  neck, shoulders, legs, feet, head, eyes, upper and lower arms, hands and fingers as skeleton bones and hands them to
  the core, which poses every other node, and the GPU bends the skin over them, so
  shoulders, elbows and knees bend continuously. Where a hand is held past the arm's reach,
  the hand still goes to the controller and the forearm's skin stretches after it. The
  built-in avatars are skinned the same way, each part wholly weighed to its bone. Each
  surface is a draw call, one per material of each mesh. A headset whose frame still runs over at every other cut of
  the quality ladder draws every player's own file as a built-in avatar in the
  file's colour ("People past the headset" in design.md). Skinning reads the weights only of the blend shapes that
  move a mesh (`scripts/engine.patch`), since a face carries hundreds at rest: on a Quest 2 that took 1.15 ms off
  three figures of a 47,000-vertex avatar whose face carries 267.
- **Materials.** Avatar Workshop's scene builder draws each of the model's material records (`AvatarScene.instance`):
  MToon by `mtoon.gd`, lilToon and Poiyomi lit from their saved shading by `toon.gd`, every other shader as its glTF
  material with the alpha mode, culling and blend order the record saved (`render_state.gd`), a material that bends a
  plug through `sps.gd`, and each particle system as a multimesh. The glTF materials stand in the garden as they are read
  (`AvatarImport._in_garden`): an unlit one lit like the rest of the garden, so an avatar darkens at dusk instead of
  glowing, and one blended without writing depth where the file blends them; each texture is sampled as its file's
  sampler and import ask (`RenderState.texture_filter`). They keep their normal maps and emission, lit a pixel, where
  the headroom takes the file whole, and lose them in its plain way ("People past the headset" in design.md).
- **AudioLink.** While an avatar with a material that reads AudioLink (`AvatarModel.audio_link`) is in the scene, it
  is in the `audio_link_readers` group and `AudioLink` (`game/src/audio_link.gd`) keeps AudioLink's texture of
  everything the game plays in the global shader uniform `audio_link`: an `AudioEffectCapture` last on the master
  bus, after every other effect, feeds the newest samples, resampled to 48 kHz, to Avatar Workshop's
  `AvatarAudioLink`, stepped once a frame on a worker and uploaded as a 128 × 32 `FORMAT_RF` texture in AudioLink's
  layout. A frame whose step is still running skips it and owes its seconds to the next. With no such avatar
  nothing is captured or stepped. The addon's Poiyomi materials draw their AudioLink terms from it: each
  emission's add, multiply and centre-out, and each matcap's intensity, emission and alpha adds.

### PhysBones and gripping

The core steps every PhysBone by VRChat's semantics on a fixed timestep: immobile, limits, gravity and falloff,
stretch and squish, colliders of every shape, and grabbing with its filters. Every game steps every avatar's
PhysBones itself, the wearer's and each other player's, from the poses it has, so no PhysBone state travels.

Every tracked hand pushes chains. Each frame every avatar is given the hands and fingers of every other shown avatar
(`Avatar.exchange`, `Session._grip_input`), the descriptor's hand and finger colliders as that avatar is posed, and the
core pushes each chain whose collision filter admits their owner, as it does with the wearer's own, so a poke moves
hair, ears or a tail.

The same exchange carries sockets. A plug is a mesh its avatar's file marks to bend, and a socket a point, on the same
avatar or another, that it may bend into. The core bends a plug through sockets within reach of its base that it can
turn into, as the tags of both allow. A hidden avatar shares neither hands nor sockets. No plug or socket state travels:
each game works the bend out from the poses it has. Nor do the choices a player makes in the expression menu, so a
socket or plug switched there changes only in that player's own game. On a Quest 2 with four figures bending
plugs within reach of each other (`demo/avatar-sockets.json`), sharing sockets took 0.2 ms more of the main thread and
no more of the GPU.

The wearer grants grabs. An empty hand takes the nearest movable bone within 12 cm on a free chain whose grab
filter allows that player (`allowSelf` for the wearer, `allowOthers` for anyone else). The root stays anchored.
A stand-in has no chains to grab. The request names the chain. The wearer's game checks availability and permission,
then picks the nearest movable bone on that chain within 20 cm of the hand to allow for pose smoothing
(`Session._hold_physbone`). The wearer's pose packet (`_pose`) maps each held PhysBone to the player, hand and
model node. Each client moves the selected node with the hand it displays (`Avatar.grips`). The chain bends between
the root and that node. Bones beyond it swing freely.

A grip keeps its initial offset unless the chain snaps to the hand. The chain's
grab movement controls how quickly it follows, and its stretch limit bounds how far it reaches.
Hold the trigger while releasing the grip to request a pose. If the holder may pose that chain, the chain keeps
that pose until a fresh hand contact or another grip. The wearer repeats the request in pose packets until the next
grip so clients that saw the hold can pose the chain even if they miss the release packet. An ordinary release lets
the chain swing free. Releasing the grip, the hand losing tracking, its player
leaving or pausing and the wearer changing avatars end a hold. The hold takes the hand before building tools act. A
packet naming a PhysBone the avatar lacks, or a malformed holder, is dropped.

Reading a file also compacts its skin bindings: unused bindings disappear and exactly
identical bone/inverse-pose bindings share an index. Geometry, weights and blend shapes
stay unchanged. It works on the importer's arrays before they become renderer meshes,
on the thread that reads the file, since reading a renderer mesh back waits on the GPU
from the main thread.

`demo/avatar-springs-host.json` and `demo/avatar-springs-guest.json` drive a real
wearer/visitor session through the ordinary grip input: the visitor waits for the wearer's grip and release before
pulling the same chain, and the wearer checks that the remote hold arrived and moved the tip.

Each player's avatar and colour go to every other player once, reliably. A pose packet carries
three transforms, the look direction in the head's frame, both hands' finger curls and palms, and who holds which
of the wearer's PhysBones, unreliable and ordered at 30 Hz, smoothed on arrival. Held implements use the same hand transforms. A reliable description of
both hands travels on change and when a peer arrives: model kind, variant, transform relative
to the visible hand, paint colour and load, source easel or book page, and whether seeds are
being offered. The same description carries a conure on either shoulder, standing on it in the
torso's frame (`Torso`), which every peer works out from the head pose as the avatar's body does.
An idle implement sends no repeated description.

`HeldItem` builds ordinary wheel tools, brushes and charcoal, both palettes and the book from
the holder's model builders. Empty or untracked hands remove their model. Painting models
carry their actual colour and load; held palettes reuse their easel's materials, including the
paint on the oil palette's board. A seed dish's separate feeding target stays alive when put away so animals never
retain a freed target; its drawing goes through the same held-model path as other tools.
Descriptions reject invalid kinds, nonfinite values and unbounded transforms. The garden's
build commands remain separate from these transient held appearances.

A thrown handful of seeds goes to every other player once, reliably: where it left the dish,
its velocity and the seed of its spread, from which each game throws the same handful
(docs/design.md, "Feeding").

## Finding each other

Every host announces itself on the local network once a second: a UDP broadcast on ports
7469–7472 carrying its game port (7480 and up), a random key, its built-in avatar, its colour,
and the hash of the player's own avatar file if they wear one. Anyone who connects over TCP to the
game's port number gets that file (its length, then its bytes), the same file every player who
joins gets anyway, so the wheel shows it before anyone joins: a game hearing a hash it lacks
fetches the file, at most two at a time, reads it on a worker thread like a joined player's,
and keeps it only if its hash is the one the beacon named.
Hold the inventory wheel and reach on into its hand mirror or gate: either becomes the
style tool's dial. The mirror's dial holds the built-in
figures and the loaded files; letting go on one wears it and updates every peer. The gate's
holds your own cairn and the nearby hosts in their avatars, with names and Steam pictures
where available, all on one ring; letting go on a host joins it, on the cairn while
visiting goes home. Changing tools or teleporting closes the dial and joins nothing.
Flat players hold Q or the left shoulder button, move the mouse or right stick onto the
mirror or gate, then across to twist, and release. Names remain the game's one text
exception.

Only gardens of a build with the same networked methods can be joined. Godot numbers a
node's RPCs by name, so a build with one more or one fewer calls the wrong methods on the
other: a visitor's digs, ponds and plants never land, and its strokes show and then vanish.
The beacon carries a fingerprint of `World`'s and `Session`'s RPCs with their arguments' names and types, `World.FORMAT`, the
shape of the meadow's ground, which a garden nobody sculpted does not send, and the names in order of the lists a session message numbers: tools, cues, built-in avatars, colours,
a held item's kind, brushes, paint media and plumages (`Session.protocol`), so a build with one
of them reordered does not join either.
A garden whose beacon carries another (or the constant 1 of builds before the fingerprint)
still appears on the dial, a faint figure, and selecting it joins nothing. Builds
from one revision always match. Builds before the fingerprint drop every beacon but their
own constant, so they list no newer garden at all.

### Names

The beacon goes to anyone on the network without the player doing anything, so it carries
nothing that says who they are. A name reaches others only by a way the player chose:

- **With Steam,** a host's Steam name and picture reach only their Steam friends, through
  Steam itself. The host puts its beacon's random key in its Steam rich presence; a friend's
  game, seeing that key in a beacon, shows the friend's Steam picture and Steam name under
  the figure. Who sees you playing is what you set in Steam. Two games on one Steam account
  on one machine share one rich presence, so only the later one is named; on two machines
  each reads only its own, so neither is. Anyone on the network can copy a
  friend's key into their own beacon, so when two gardens announce one key neither is named.
- **Without Steam,** the avatars dial includes your own figure under a name the game
  offers, faint while only you can see it. Pick it and the name joins your beacon; pick it
  again for another. The game keeps the name you picked for later starts. A host who never
  picked one stands unnamed.

`Persona` (game/src/persona.gd) holds all of this. Steam is optional: only a Steam package
(`scripts/package.sh TARGET OUT steam`, or the Frame's `scripts/android.sh lepton OUT steam`) carries the GodotSteam extension and Valve's
`steam_api` library, and the game starts Steam only when Steam launched it (`SteamAppId`
in its environment) or a script names an app with `--steam-app ID`. Every other build and
launch plays without Steam on the same code path.

`--join ADDRESS[:PORT]`, `--avatar N`, `--name NAME` (a picked name) and `--steam-app ID`
are launch arguments for scripts and tests. `demo/avatar-wheel.json` captures the wheel; Valve's
test app 480 stands in for this game's app in development.

Only a game a player launched beacons on the network. One started with `--script`,
`--join` or `--port`, or built inside a test, sends its beacon to this machine's loopback address only
and listens there only, so a player never sees a scripted or test instance on the wheel.
Scripts can select a private four-port discovery range with `--beacon-port BASE`.
`coop.py` reserves a separate range for each run, so unrelated headless instances
cannot take its listeners. Player launches still use ports 7469–7472.
Scripts on one machine still find each other by beacon, and scripts that play with another
machine (the bench's players) connect with `--join`. `tests/test_beacon.gd` fails if a
scripted or test instance beacons past loopback.

## Proof

`scripts/coop.py OUT [N]` plays N headless instances on one machine (four by default,
two through eight supported):
1. One hosts; a second discovers its beacon and joins through the inventory wheel wearing
   a custom VRM 1.0 avatar.
2. Both build walls, houses, plants, paths, ground and a pond, and exercise deletion,
   undo, redo and edits to each other's builds.
3. The pair samples settled co-op before any late joiner starts.
4. N-2 players join late with custom VRM 0.x/1.0 files. Each builds and undoes its own
   wall, in command order. Every player waits for all avatars to load before another
   sample of the same settled garden.
5. Every player records its garden and all remote avatar hashes. Nobody leaves until
   every view and cost sample exists; the visitor then goes home and records its own
   garden. A script error, a player losing the garden it visits, a failed check, or a
   stretch in which no player takes a step while together they spend `QUIET_CPU`
   CPU-seconds fails the run. There are no retries, and only quitting has a wall-clock limit
   (`EXIT_HANG`): a loaded machine makes the rest slower.

The JSON gestures in `demo/coop-host.json` and `demo/coop-join.json` supply the initial
building sequence through their first digest. `scripts/coop.py` supplies the N-player
barriers and teardown. `tests/test_coop.py` checks the choreography and plays the two-player reshape and full runs. The harness reserves
its discovery range with a socket outside the four listener ports, leaving all four
available to players.

All N gardens must match the expected build, including laid stones, plants, paths,
ground and ponds. Every player must see N-1 avatars and the exact multiset of other
players' custom-file hashes (N-1 on the host, N-2 on each visitor). The returning
visitor must recover its own garden. `tests/test_world.gd` covers the undo rule, the
schema and the snapshot round trip. `tests/test_avatar.gd` reads the public sample avatars in
`tests/avatars/` (VRM 1.0 and 0.x) and checks the limits, the pose, the arms' reach, and that
one model in both versions stands alike, that each bends its skin where the file's own skin puts it, and that
Avatar Workshop's fixture reads, poses, reaches and bends as the VRM samples do. `tests/test_posture.gd` checks that each recorded pose, held at any heading over ground at any height, reads as itself, that crouches stand, that a ledge needs a drop ahead, the dwell and blend, and that every built-in and sample avatar keeps its eyes and hands on their tracked points through every pose and blend while its body bones turn as the recording's did.

`scripts/coop.py OUT --flat` renders a host and a flat-screen player (`--flat`) on one machine,
each wearing a sample avatar from its own avatars folder: the flat-screen player hears the
host's beacon, opens the shared inventory wheel and picks the host's figure (in
the host's file), walks up to the host and takes a photo of it into `OUT/photos`; the
host's captures show it standing in the garden in its own file. `tests/test_flat.gd`
covers its controls, its hands' pose and that none of its controls sends an edit.

## Budget

Each remote player costs one avatar pose a frame, as their avatar follows their latest pose
packet, and on the host the relaying of their packets; networking otherwise adds only reading
sockets and sending one pose packet every `Session.POSE_EVERY` seconds. Each remote player adds about seven
small draw calls and some two thousand triangles. On a Quest 2, before those bodies had their gowns, eight figures posed every frame in the meadow (`demo/avatar-cost.json`
under `scripts/bench.sh OUT --android`, its figures step timing each figure's pose on the main thread) cost, per avatar
pose, 179.3 µs for a built-in avatar standing and 174.8 µs lying and sitting in turn, a pose change every 1.2 s with
its blend, the classifier included: lying and sitting measured no dearer. The crimsom sample VRM's eight figures
were drawn as built-in bodies there, the GPU lacking the headroom its file needs, and cost 178.7 and 177.9 µs. Every
phase held the 11.1 ms GPU budget, at most 9.66 ms
([record](../perf/quest-2/avatar-cost/20261206T062250Z-8bf7dc2.json)). Reading what is under a player asks every
build, so it is read again only as they move. The stress scene's `avatars/posture` phase poses eight figures lying
and sitting in view beside `avatars/wave` and `avatars/chains`. Frame times with 1, 2 and 4 players in the stress scene are under
"Measurements".

## Increments

1. Local network co-op: command log, per-player undo, late join, avatars, discovery. (Done.)
2. Over the internet: a relay or hole punching, and a way to invite a friend.
3. A player's own VRM avatar, sent to the others when they join. (Done.)

## Measurements

### Headless co-op CPU and traffic

`coop.py` writes `costs.json`, raw `*-cost.json` ENet samples and
`process-cpu.json` process-counter samples alongside the gardens and logs. Each
phase lasts four wall-clock seconds after all peers have loaded the other avatars
and the garden has settled. The two-player phase precedes the N-player phase in
the same host and visitor processes; the late joiners build and undo before the
second phase, leaving the same garden. These samples measure idle pose streaming,
not initial avatar transfer or peak building traffic.

Traffic is ENet's sent/received byte counters divided by measured elapsed time,
per process; it excludes discovery and UDP/IP headers. Clients communicate through
the host, which also relays traffic between visitors, so its load grows faster than
a visitor's. CPU is the delta of Linux `/proc/PID/stat` user + system CPU ticks over
the sample window, in milliseconds per second (1000 is one fully occupied core).
The harness polls at 100 ms and uses the first and last samples inside each window.
Godot's elapsed process/physics milliseconds per frame are also retained, but those
include scheduler delays and are not the CPU measurement. Runs share a busy desktop;
they establish neither headset frame rate nor a device CPU budget.

Where a player's CPU goes, from main-thread user instructions per frame (`perf stat`, which a
busy machine does not inflate) with parts of the work removed in turn: at the host, of about
0.32 million instructions per frame per added player, the avatar follow is about 0.15 million
(one `Avatar.pose`, about 150 thousand instructions, most of it GDScript), relaying and handling
pose packets about 0.1 million, and the remaining 0.09 million is within run-to-run noise.
System time is 3–6% of the process's CPU; the frame loop sleeps between frames rather than
polling.


`CAIRNFOLD_PLAYERS=N scripts/bench.sh OUT ...` plays the stress scene with N-1 other
players, headless on the benching machine, who join the measured instance and stand in
view streaming their heads and hands. The measured instance waits for all of them before
its first phase.

On the Steam Frame, with the bench's earlier flat-window mode (both eyes' pixels in one
window, about a third of the headset's XR cost; see "Frame measurements" in
[design.md](design.md)), GPU milliseconds per frame:

| Phase | 1 player | 2 players | 4 players |
| --- | --- | --- | --- |
| Meadow, from the air | 3.54 | 3.53 | 3.59 |
| Meadow, standing | 3.51 | 3.61 | 3.63 |
| Every flora pool full, standing | 6.35 | 6.49 | 6.46 |
| Walls on a 15 m disc, from the air | 7.03 | 7.06 | 7.02 |
| Walls on a 25 m disc, from the air | 13.41 | 13.25 | 13.19 |
| Walls on a 25 m disc, standing | 12.83 | 14.41 | 12.58 |
| Village, from the air | 7.53 | 7.53 | 7.56 |
| Village, standing | 8.41 | 8.85 | 9.10 |
| Hills, standing | 12.86 | 13.94 | 14.03 |

Each other player adds about 7 draw calls, and an avatar casts no shadow. From the air,
other players cost at most 0.4 ms. Standing phases cost up to 1.2 ms more with players,
for example hills 12.86, 13.94 and 14.03 ms. That figure is an upper bound. There is one
run per player count, and the scene itself differs between runs by up to 8% in
primitives (the village from the ground: 2.73 M, 2.96 M and 2.78 M), so the avatars'
own cost is not separated from the scene's differences.

On the Quest 2 (`bench.sh OUT --android APK`, in the headset with its clocks held at
level 4), the game's GPU milliseconds per frame, taken from the runtime's own per-frame
reading, the median of three runs at each player count:

| Phase | 1 player | 4 players |
| --- | --- | --- |
| Meadow, from the air | 32.37 | 32.92 |
| Meadow, standing | 22.73 | 22.96 |
| Every flora pool full, standing | 31.92 | 31.17 |
| Walls on a 25 m disc, from the air | 50.77 | 50.91 |
| Village, from the air | 73.59 | 77.02 |
| Village, standing | 40.76 | 40.45 |
| Hills, standing | 52.75 | 50.85 |
| The camera held up, standing | 57.60 | 57.49 |

Three other players add a median of 21 draw calls a phase, about 7 each. The primitives of a phase
agree between runs of one player count to within 15% (the villages) and mostly to a few
percent. Over the 38 phases the median change with 3 other players is -0.13 ms, and single
phases move between -7.7 and +3.4 ms. That spread is the headset's, not the players': the
same phase at the same clocks can differ by more between two runs of one player count. In
the first run of each count the phases without walls or houses read 13 to 32 ms; in the
other runs they read 23 to 43 ms.

Other players do not make a photo cost more. Holding the camera up, its screen drawing the
lens's view, costs the same with and without them: 57.6 and 57.5 ms. The photo phase used to take five photos back to back. The runtime reads GPU time once a
second, so the photos fell two, three or none to a reading, and on one build the phase read
71.2, 71.8 and 71.8 ms at 1 player and 57.1, 48.7 and 72.2 ms at 4. It now takes a photo a
second, and every reading in it holds one. Three runs read 62.4 and 54.0 ms at 1 player
and 52.4 ms at 4.

Earlier runs disagreed by about twice in draw calls and primitives in 13 of 34 phases.
Each phase ended with a view capture, which on a headset renders the view again through
the photo viewport. Whichever second caught that frame doubled the phase's draw calls and
primitives. The captures now stand outside the phases.

Every phase is over the then 12.5 ms budget in these runs, the bare meadow included, so the
budget verdict belongs to the stress scene and the headset's state. Co-op costs a fraction
of a millisecond per player against it.

Every APK must hold the network permission. Without it, every socket the game
opens fails, it hosts nothing, and no one can join. With it, a Quest and a desktop find
each other by beacon within seconds, both ways. `scripts/android.sh` refuses an APK whose manifest
lacks it.

### A player's own avatar

`CAIRNFOLD_GUEST_AVATAR=FILE.vrm` dresses the other players in a VRM, and
`CAIRNFOLD_SCENE=demo/avatars.json` looks at them three ways, three times over: close
(one of them 3.6 m away, the others behind), across the meadow (all three, 6 to 18 m)
and away (none in view). The VRM is the CC0 VRoid sample AvatarSample_D (VRM 1.0, 16.6 MB),
which read as 15,000 triangles in 17 surfaces when these runs were made.

On the Quest 2, `CAIRNFOLD_PLAYERS=4 bench.sh OUT --android APK`, the game's GPU
milliseconds per frame, median of each phase. "Arrived" counts the other players whose
file the headset read and wore (the game logs `session: player N wears`). The close view
reads about 22.6 ms whenever the near player's file did not arrive:

| Other players wear | Arrived | Limits | Close | Across | Away |
| --- | --- | --- | --- | --- | --- |
| built-in | | | 22.81 | 24.20 | 23.43 |
| built-in | | | 22.82 | 24.22 | 23.42 |
| the VRM | 2 | 20,000 triangles, 1024 px | 25.75 | 27.45 | 23.68 |
| the VRM | 2 | 20,000 triangles, 1024 px | 25.85 | 27.46 | 23.45 |
| the VRM | 2 | 20,000 triangles, 1024 px | 25.99 | 26.83 | 23.82 |
| the VRM | 2 | 20,000 triangles, 1024 px | 22.55 | 26.22 | 23.50 |
| the VRM | 1 | 20,000 triangles, 1024 px | 25.90 | 26.55 | 23.51 |
| the VRM | 2 | 5,000 triangles, 512 px | 22.53 | 26.09 | 23.46 |
| the VRM | 2 | 5,000 triangles, 512 px | 22.56 | 26.08 | 23.58 |
| the VRM | 1 | 5,000 triangles, 512 px, alpha cut out | 22.62 | 26.04 | 23.53 |
| the VRM | 1 | 5,000 triangles, 512 px, alpha cut out | 25.46 | 26.31 | 23.45 |

On the Steam Frame, in its XR session unworn, the same scene and three other players
from another machine (the measured instance launched with `--port 7480` so they can join),
the game's GPU milliseconds per frame, two runs each. All three files arrived every time:

| Other players wear | Close | Across | Away |
| --- | --- | --- | --- |
| built-in | 6.75 | 7.22 | 6.91 |
| built-in | 6.75 | 7.20 | 6.90 |
| the VRM | 7.67 | 7.96 | 6.90 |
| the VRM | 7.69 | 7.97 | 6.91 |

Three VRMs cost the Frame 0.9 ms close and 0.75 ms across the meadow, and nothing out of
view: under a millisecond for all three, well inside its frame.

On the Quest 2, the VRM in view cost the headset 2 to 3 ms a frame, and neither the triangles,
the texture size nor alpha blending was what cost. `CAIRNFOLD_SCENE=demo/avatar-cost.json`
finds what does on one headset with no network in the way: its `figures` step stands three
other players, re-posed every frame as streamed poses pose them, at the spots above, in
built-in avatars or in the VRM, which `bench.sh` pushes from `CAIRNFOLD_GUEST_AVATAR`, and
looks at them close (one in view), across the meadow (all three) and away, three times over,
built-in and VRM in turn. Taking one thing at a time off the VRM as it was then read, the one at 3.6 m
cost a Quest 2 1.94 ms a frame over built-ins, at the top of the quality ladder of the time,
and each took off:

| Taken off | Saved |
| --- | --- |
| Skinning (its GPU pass over every vertex, every frame) | 0.79 |
| Both sides drawn | 0.45 |
| Normal maps | 0.39 |
| Emission | 0.21 |
| Alpha | 0.19 |
| All five | 1.68 of 1.94 |

The VRM then read as rigid parts with plain materials, and lighting each pixel was the
largest share left, 0.6 ms of the three across the meadow, so a file's plain way lights it once a vertex.
Quest 2, quality step 6, median GPU milliseconds of three runs of each phase, before avatars
were skinned again (see "Skinned bodies" for skinning's cost now):

| Other players wear | Close (one in view) | Across (three) | Away (none) |
| --- | --- | --- | --- |
| built-in | 7.23 | 7.88 | 7.86 |
| the VRM, skinned, as read before | 8.85 | 10.00 | 7.90 |
| the VRM, rigid and plain | 7.71 | 8.88 | 7.88 |

The VRM in view costs 0.5 ms close and 0.34 ms each across the meadow, from 1.6 and 0.7, and
nothing out of view.

Every file arrives. With the Quest 2 hosting over Wi-Fi, the three 16.6 MB files cross the
link at once, and a burst of loss leaves some of a sender's packets unacknowledged for seconds.
ENet's default timeout dropped a live player for that within about 15 s, so the files that player
was sending and relaying never arrived. A player is now dropped only after 30 s without an
acknowledgement; on the Quest 2, all three files arrive and are worn within 25 s.

### Shared avatar runtime

Every avatar runs on one runtime, the evaluation core of [Avatar Workshop](https://github.com/bddap-bot/avatar-workshop)
(MIT OR Apache-2.0), a Rust library the game links as a GDExtension. It reads model files and VRMs, plays the animator
on the parameters the expression menu sets, runs PhysBones, constraints, contacts and particle systems, and hands each
frame to the scene: its MToon materials drawn by the addon's `mtoon.gd`, which follows three-vrm's MToon shader and
UniVRM's screen outlines, its lilToon and Poiyomi materials by `toon.gd`, a material that bends a plug by `sps.gd`,
every other material's glTF fallback with its own alpha mode, culling and order, and each particle system as a multimesh
its clips can show, hide and recolour. The game gives the core the avatar's root in global space each frame, where the
addon draws the particles; the wearer's eyes see their own avatar's particles but those its head emits. The scene buffer
holds the square root of linear light (`scripts/engine.patch`), so `project.godot` sets
`avatar_workshop/rendering/square_root_scene_buffer` and blended materials fit UniVRM's linear mix instead of mixing
square roots. `Look` gives the toon materials the sky's mean as their ambient light, which they cap and layer with the
sun's, and the sun's own colour, which tints their matcaps and fades their fluorescent glow. Avatar selection, networking, tracked poses, the fallback materials' lighting and quality policy stay in
the game.

`game/addons/avatar_workshop/source.json` pins the upstream commit and its archive's SHA256, from which
`scripts/avatar_core.sh` builds the extension for each target (docs/package-notices.md, "Avatar evaluation core"),
and the SHA256 of each vendored file: the extension's descriptor, the scene builder `avatar_scene.gd`, the
materials it draws with (`mtoon.gd`, `toon.gd`, `sps.gd`, `render_state.gd` and their shader includes) with the
three-vrm and UniVRM notices they carry, the AudioLink notice of the core's AudioLink port, its MIT and Apache-2.0
texts and the fixture `unity-synthetic.glb`, which holds every PhysBone, constraint, contact and menu control kind.
To update, copy every file of the new commit's `addons/avatar_workshop` the scene builder reaches, update the commit
and hashes, then run `scripts/test.sh`; its pin check rejects local edits to upstream files. Make runtime changes
upstream first. Its licence texts ship beside the runtime.
