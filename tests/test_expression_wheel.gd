extends "res://../tests/support/suite.gd"



func _open(hand: Hand, slot := "expressions") -> void:
	Hand.injected_reach.erase(hand.tracker)
	Buttons.injected["%s/by_button" % hand.tracker] = true
	await frames(2)
	var tree := hand.inventory()
	for at in ToolWheel.sweep(tree, ToolWheel.paths(tree)[slot]):
		Hand.injected_reach[hand.tracker] = at
		await frames(2)
	if slot == "expressions":
		Hand.injected_reach[hand.tracker] = Vector2.ZERO
	await frames(2)


func _release(hand: Hand) -> void:
	Buttons.injected.erase("%s/by_button" % hand.tracker)
	await frames(2)
	Hand.injected_reach.erase(hand.tracker)


func _fixture() -> Avatar:
	return Avatar.open(Avatar.read(FileAccess.get_file_as_bytes(Avatar.FIXTURE)), Color.WHITE, "expression-test")


## Whether a renderer at or under the fixture's Hat node draws.
func _hat_shown(avatar: Avatar) -> bool:
	var json: Dictionary = avatar.worn.packed.json
	var nodes: Array = avatar.worn.packed.nodes
	var hat: String = str(nodes[nodes.find_custom(func(p: NodePath) -> bool: return String(p.get_name(p.get_name_count() - 1)) == "Hat" if not p.is_empty() else false)])
	var shown := false
	for r in (json.renderers as Array).size():
		if str(nodes[int(json.renderers[r].node)]).begins_with(hat):
			shown = shown or avatar.evaluator.shown(r)
	return shown


func _run() -> void:
	boot_main()
	await until(func() -> bool: return main.rig.expression_store.loaded, "saved expressions read")
	var avatar := _fixture()
	main.rig.wear(avatar)
	await frames(2)
	var hat_at_rest := _hat_shown(avatar)
	var hand := main.rig.right
	hand.held_still = true
	await _open(hand)
	check(hand.expressions != null and hand._wheel != null, "the B/Y people slot opens the existing wheel on the avatar's controls")
	Hand.injected_reach[hand.tracker] = Vector2(0, ToolWheel.RADIUS)
	await frames(2)
	await _release(hand)
	await frames(2)
	check(avatar.menu.values.Hat == 1.0 and avatar.evaluator.parameters().Hat == 1.0, "releasing on the Hat slot toggles its parameter in the core")
	check(_hat_shown(avatar) != hat_at_rest, "the wheel toggle changes the worn avatar")
	await _open(hand)
	Hand.injected_reach[hand.tracker] = ToolWheel.ring_dirs()[6] * ToolWheel.RADIUS
	await frames(1)
	Hand.injected_reach[hand.tracker] = Vector2.ZERO
	await frames(2)
	check(hand.expressions.controls().size() == 6 and avatar.menu.values.InPuppets == 1.0, "a submenu opens another wheel and sets its gate")
	Hand.injected_reach[hand.tracker] = ToolWheel.ring_dirs()[0] * ToolWheel.RADIUS
	await frames(1)
	Hand.injected_reach[hand.tracker] = Vector2.ZERO
	Hand.injected_sticks[hand.tracker] = Vector2(-0.4, 0.6)
	await frames(2)
	check(is_equal_approx(avatar.menu.values.PuppetX, -0.4) and is_equal_approx(avatar.menu.values.PuppetY, 0.6), "the active axis puppet reads the right thumbstick")
	await _release(hand)
	check(hand.picking and hand.expressions != null, "releasing B frees the thumb while the axis puppet stays active")
	Hand.injected_sticks[hand.tracker] = Vector2(-0.8, 0.2)
	await frames(2)
	check(is_equal_approx(avatar.menu.values.PuppetX, -0.8), "the free thumb continues operating the puppet")
	Buttons.injected["right_hand/by_button"] = true
	await frames(2)
	await _release(hand)
	Hand.injected_sticks.erase(hand.tracker)
	check(avatar.menu.values.InPuppets == 0.0, "closing the wheel clears the submenu's gate")
	check(is_equal_approx(avatar.menu.values.PuppetX, -0.8), "closing the wheel keeps the puppet's axes")
	main.rig.wear(Avatar.open(Avatar.built_in(0), Color.WHITE, "other"))
	await frames(2)
	main.rig.wear(_fixture())
	await frames(2)
	check(main.rig.body.menu.values.Hat == 1.0, "switching away and back restores this avatar's saved toggle")
	main.rig.body.menu.put("Smile", 0.9)
	await frames(2)
	await _open(hand, "reset")
	await _release(hand)
	var menu := main.rig.body.menu
	check(menu.values.Hat == 0.0 and menu.values.Smile == 0.0 and menu.values.Hue == 0.25 and menu.values.PuppetX == 0.0, "the reset slot returns every parameter to the creator's default: %s" % [menu.values])
	await frames(60)
	check(_hat_shown(main.rig.body) == hat_at_rest, "the reset avatar shows its default look, once its transition has run")
	check(not main.rig.expression_store.chosen.has("expression-test"), "reset forgets the avatar's saved parameters")
	main.rig.wear(Avatar.open(Avatar.built_in(0), Color.WHITE, "other"))
	await frames(2)
	main.rig.wear(_fixture())
	await frames(2)
	check(main.rig.body.menu.values.Hat == 0.0, "wearing it again after reset keeps the defaults")
	finish()
