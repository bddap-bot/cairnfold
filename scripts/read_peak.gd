extends SceneTree

## Run by scripts/read_peaks.py: reads the avatar file READ_PEAK_FILE once within READ_PEAK_BUDGET bytes of textures, as
## a player's own is read, and prints a `READ_PEAK` line of JSON, every figure in bytes.

const ROOM := 1 << 40


## Swapped memory is held still, and a loaded machine swaps.
static func _held() -> int:
	return Metrics.status_bytes("VmRSS") + Metrics.status_bytes("VmSwap")


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var path := OS.get_environment("READ_PEAK_FILE")
	var budget := OS.get_environment("READ_PEAK_BUDGET").to_int()
	AvatarModel.release_freed()
	var start := _held()
	var out := {"file": path.get_file()}
	var done := [false]
	var watch := Thread.new()
	watch.start(func() -> int:
		var peak := 0
		while not done[0]:
			peak = maxi(peak, _held())
			OS.delay_msec(5)
		return peak)
	var task := Thread.new()
	task.start(func() -> void:
		var bytes := Avatar.file_bytes(path, ROOM)
		out.size = bytes.size()
		out.needs = Avatar.needs(AvatarImport.header(bytes), budget)
		var began := Time.get_ticks_msec()
		var worn := Avatar.read(bytes, ROOM, budget)
		out.read = worn != null
		if worn != null:
			worn.prepare_player()
		out.ms = Time.get_ticks_msec() - began
		out.textures = worn.texture_bytes if worn != null else 0
		out.end = _held() - start)
	while task.is_alive():
		await process_frame
	task.wait_to_finish()
	done[0] = true
	out.peak = maxi(watch.wait_to_finish(), Metrics.status_bytes("VmHWM")) - start
	print("READ_PEAK " + JSON.stringify(out))
	quit(0 if out.read else 1)
