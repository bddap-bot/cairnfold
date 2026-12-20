extends "res://../tests/support/suite.gd"


class Simulation:
	extends Node
	var frames := 0
	func _process(_delta: float) -> void:
		frames += 1


func _game(label: String) -> Main:
	var branch := Node.new()
	branch.name = label
	root.add_child(branch)
	set_multiplayer(SceneMultiplayer.new(), branch.get_path())
	var game := Main.new()
	game.name = "Game"
	branch.add_child(game)
	return game


func _pause_drops_the_aim(game: Main) -> void:
	var rig := game.rig
	rig.left.global_transform = Transform3D(Basis.looking_at(Vector3(0, -0.3, -1), Vector3.UP), rig.head.global_position + Vector3(0, -0.4, -0.3))
	Hand.injected_sticks["left_hand"] = Vector2(0, 1)
	await frames(4)
	check(rig.aim_hand == rig.left and rig._landing.visible, "the left stick aims a teleport")
	var at := rig.global_position
	game.xr.session_visible.emit()
	await process_frame
	check(rig.aim_hand == null and not rig._landing.visible, "pausing drops the aim and hides its halo")
	Hand.injected_sticks.clear()
	await process_frame
	game.xr.session_focussed.emit()
	await frames(12)
	check(rig.global_position == at, "the stick let go during the pause teleports nowhere")


func _a_guest_s_throw_lands_for_the_host(host: Main, guest: Main) -> void:
	var from := guest.rig.head.global_position + Vector3(0, 0, -0.5)
	guest.feed_tool.throw(from, Vector3(0, 1, -1))
	await until(func() -> bool: return host.feed_tool.handfuls.any(func(h: Handful) -> bool: return h.position == from), "the host sees the guest's handful thrown")


func _the_guest_goes_home(host: Main, guest: Main, home: Dictionary) -> void:
	guest.session.go_home()
	await until(func() -> bool: return guest.world.snapshot() == home, "the guest's own garden comes back when they go home")
	await until(func() -> bool: return host.session.avatars.is_empty(), "the host lets the guest's avatar go")


func _idle_pause(host: Main, guest: Main) -> void:
	# ENet uses real time. Measure silence in fixed frames instead, on the test peers' patient links.
	const FPS := 60
	const SILENCE_FRAMES := ceili(Session.SILENCE * FPS / 1000.0)
	var remote := {host: guest.multiplayer.get_unique_id(), guest: 1}
	var last_pose := {}
	var heard_at := {host: 0, guest: 0}
	for game: Main in remote:
		last_pose[game] = game.session._targets.get(remote[game])
	for frame in range(1, SILENCE_FRAMES + 5 * FPS + 1):
		await process_frame
		for game: Main in remote:
			# Each received pose replaces the target even when the player holds still.
			var pose: Variant = game.session._targets.get(remote[game])
			if pose != null and not is_same(pose, last_pose[game]):
				last_pose[game] = pose
				heard_at[game] = frame
			if frame - heard_at[game] >= SILENCE_FRAMES:
				check(false, "%s stopped receiving poses during the pause" % game.get_parent().name)
				return


func _run() -> void:
	var host := _game("Host")
	var guest := _game("Guest")
	host.session.first_port = Session.PORT + 48
	host.session.host()
	check(host.session.port != 0, "host opens a local co-op session")
	host.world.submit({"op": "plant", "kind": "tree", "seed": 4, "at": host.world.terrain.ground(2, 2)})
	await until(func() -> bool: return host.world.seq > 0, "the host plants a tree the guest's garden lacks")
	var home := guest.world.snapshot()
	guest.session.join("127.0.0.1", host.session.port)
	await until(func() -> bool: return host.session.players() == 2 and guest.session.avatars.has(1), "co-op peer joins before focus loss")
	await until(func() -> bool: return guest.world.seq == host.world.seq, "the guest is given the host's garden")
	await _a_guest_s_throw_lands_for_the_host(host, guest)
	var peer := guest.multiplayer.multiplayer_peer
	var ids := host.multiplayer.get_peers()
	var sim := Simulation.new()
	guest.add_child(sim)
	var audio := AudioStreamPlayer.new()
	audio.stream = load("res://audio/lap.ogg")
	guest.add_child(audio)
	audio.play()
	var cues := Cues._live
	var cue_voice: AudioStreamPlayer3D = cues._voices[0]
	cue_voice.stream = audio.stream
	cue_voice.play()
	guest.xr = OpenXRInterface.new()
	guest._watch_xr()
	guest.xr.session_focussed.emit()
	await process_frame
	check(not paused and not audio.stream_paused, "focused game runs with audio")
	for signal_name in ["session_visible", "session_synchronized", "session_stopping", "idle", "session_begun"]:
		if signal_name == "idle":
			guest._xr_state(OpenXRInterface.SESSION_STATE_IDLE)
		else:
			guest.xr.emit_signal(signal_name)
		var stopped_at := sim.frames
		var network_clock := guest.session._clock
		var cue_clock := cues._clock
		await frames(12)
		if signal_name == "idle":
			await _idle_pause(host, guest)
		check(paused and sim.frames == stopped_at and audio.stream_paused, "%s pauses simulation and audio" % signal_name)
		check(not guest.rig.left.visible and not guest.rig.right.visible, "%s hides the player's hands" % signal_name)
		check(cue_voice.stream_paused and cues._clock == cue_clock, "%s pauses action sounds and queued haptics" % signal_name)
		check(guest.session._clock > network_clock, "%s keeps networking processing" % signal_name)
		check(not root.get_node("AudioLifetime")._quitting and is_instance_valid(guest), "%s never quits" % signal_name)
		check(host.multiplayer.get_peers() == ids and guest.multiplayer.multiplayer_peer == peer and guest.session.avatars.has(1), "%s preserves the same co-op peer" % signal_name)
	Buttons.injected["left_hand/ax_button"] = true
	var undos: int = Cues.asked.get(Cues.Act.UNDO, 0)
	guest.xr.session_focussed.emit()
	var before := sim.frames
	await frames(12)
	check(not paused and sim.frames > before and not audio.stream_paused, "focus return resumes simulation and audio")
	check(Cues.asked.get(Cues.Act.UNDO, 0) == undos, "a button pressed in the system menu and still held fires nothing on return")
	Buttons.injected.clear()
	await _pause_drops_the_aim(guest)
	check(guest.rig.left.visible and guest.rig.right.visible, "focus return shows the player's hands")
	check(not root.get_node("AudioLifetime")._quitting and host.multiplayer.get_peers() == ids and guest.multiplayer.multiplayer_peer == peer, "return retains the game and co-op connection")
	guest.args["script"] = "demo/costs.json"
	guest.xr.session_visible.emit()
	before = sim.frames
	await frames(12)
	check(not paused and sim.frames > before, "a scripted game plays on without focus")
	await _the_guest_goes_home(host, guest, home)
	finish()
