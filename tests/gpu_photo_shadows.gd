extends "res://../tests/support/booted.gd"

## Least share of the photo a cast shadow must darken.
const SHADED := 0.02


func _run() -> void:
	await play([
		{"op": "place", "x": 0, "z": 14},
		{"op": "house", "at": [0, 0], "size": [6, 4], "seconds": 0.3},
	])
	var shadowless := range(Quality.ladder.size()).filter(func(i: int) -> bool: return not Quality.ladder[i].shadows)
	check(not shadowless.is_empty(), "the ladder has a rung without the sun's shadows")
	if shadowless.is_empty():
		finish()
		return
	var look: Look = main.look
	for n: int in [shadowless[0], shadowless[-1]]:
		main.quality.pin = n
		await until(func() -> bool: return not look.sun.shadow_enabled, "rung %d turns the sun's shadows off" % n)
		var at := Transform3D.IDENTITY.looking_at(Vector3(0, 1, 0) - Vector3(9, 6, 12), Vector3.UP)
		at.origin = Vector3(9, 6 + main.world.terrain.height_at(9, 12), 12)
		var lit := await main.photo_tool.render(at, PhotoTool.FOV, Quality.PHOTO_MASK)
		var casts := look.photo_sun.shadow_enabled
		look.photo_sun.shadow_enabled = false
		var flat := await main.photo_tool.render(at, PhotoTool.FOV, Quality.PHOTO_MASK)
		look.photo_sun.shadow_enabled = casts
		var share := _darker(lit, flat)
		print("rung %d: the photo is darker than without its sun's shadows on %.1f%% of it" % [n, share * 100.0])
		check(share >= SHADED, "a photo at rung %d has cast shadows: darker on %.1f%% of it than without them, not %.0f%%" % [n, share * 100.0, SHADED * 100.0])
	_sweep()
	finish()


func _sweep() -> void:
	var folder := OS.get_cache_dir().path_join("cairnfold-shadow-sweep-%d" % OS.get_process_id())
	OS.set_environment("CAIRNFOLD_SHADOW_OUT", folder)
	var said := []
	var code := OS.execute(ProjectSettings.globalize_path("res://../scripts/timeout.sh"), ["300", OS.get_executable_path(), "--path", ProjectSettings.globalize_path("res://"), "--xr-mode", "off", "--fixed-fps", "60",
		"--resolution", "64x64", "--script", ProjectSettings.globalize_path("res://../scripts/shadows.gd")], said, true)
	var made := Array(DirAccess.get_files_at(folder))
	var swept := range(-40, 41, 10).all(func(yaw: int) -> bool: return made.has("shadow-yaw-%d.json" % yaw) and made.has("shadow-yaw-%d-eye-0.png" % yaw))
	check(code == 0 and swept and not said[0].contains("SCRIPT ERROR"), "scripts/shadows.gd captures every yaw of its sweep: exit %d, %s\n%s" % [code, made, said[0].right(4000)])
	for name in made:
		DirAccess.remove_absolute(folder.path_join(name))
	DirAccess.remove_absolute(folder)


static func _darker(a: Image, b: Image) -> float:
	if a == null or b == null or a.get_size() != b.get_size():
		return 0.0
	var n := 0
	var dark := 0
	for y in range(0, a.get_height(), 8):
		for x in range(0, a.get_width(), 8):
			n += 1
			dark += int(a.get_pixel(x, y).get_luminance() <= 0.8 * b.get_pixel(x, y).get_luminance())
	return float(dark) / n
