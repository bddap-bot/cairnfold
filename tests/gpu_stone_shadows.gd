extends "res://../tests/support/suite.gd"

const SIZE := Vector2i(400, 300)
## Pixels a face runs flat over with no joint in it.
const FLAT := 5
## The share of its light a pixel keeps where the sun reaches it.
const LIT := 0.9
## What is seen, from where and towards where; the second lies as far off as two of the sun's splits blend.
const VIEWS := [
	["the gable", [-12, 3, 2], [-3, 4, 0]],
	["the gable up close", [-6.7, 3, 1], [-3, 3.4, 0.6]],
]


static func _luma(image: Image) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for y in image.get_height():
		for x in image.get_width():
			out.append(image.get_pixel(x, y).get_luminance())
	return out


## Pixels within a stone's face that shadows darken between two sunlit neighbours, and those they leave
## sunlit: {marks, sunlit, face}.
static func _marks(shaded: PackedFloat32Array, bare: PackedFloat32Array) -> Dictionary:
	var marks := 0
	var sunlit := 0
	var face := 0
	var sides: Array[int] = [1, SIZE.x, SIZE.x + 1, SIZE.x - 1]
	for y in range(FLAT, SIZE.y - FLAT):
		for x in range(FLAT, SIZE.x - FLAT):
			var at := y * SIZE.x + x
			var low := INF
			var high := -INF
			for v in range(-FLAT, FLAT + 1):
				for u in range(-FLAT, FLAT + 1):
					var l := bare[at + v * SIZE.x + u]
					low = minf(low, l)
					high = maxf(high, l)
			if high - low > 0.1 or low < 0.05:
				continue
			face += 1
			var share := shaded[at] / bare[at]
			if share > LIT:
				sunlit += 1
			for side in sides:
				var beside := minf(shaded[at - side] / bare[at - side], shaded[at + side] / bare[at + side])
				if beside > LIT and share < beside - 0.02:
					marks += 1
					break
	return {"marks": marks, "sunlit": sunlit, "face": face}


## The luma of each of VIEWS.
func _views() -> Array[PackedFloat32Array]:
	var out: Array[PackedFloat32Array] = []
	for view: Array in VIEWS:
		await play([{"op": "view", "eye": view[1], "at": view[2]}])
		root.get_camera_3d().fov = 22.0
		out.append(_luma(await drawn()))
	return out


func _run() -> void:
	root.mesh_lod_threshold = 0.0
	root.size = SIZE
	boot_main()
	await process_frame
	var house := {"op": "house", "at": [0, 0], "size": [6, 4], "seed": 7, "seconds": 0.1}
	await play([{"op": "budget", "bounded": false}, {"op": "quality", "step": 0}, {"op": "place", "x": 0, "z": 14}, house])
	await laid()
	await play([house.merged({"on": true})])
	await laid()
	await light_settled(0.4158)
	await play([{"op": "layer", "name": "all", "mode": "off"}, {"op": "layer", "name": "masonry"}, {"op": "layer", "name": "sun"}, {"op": "layer", "name": "ambient"}, {"op": "layer", "name": "shadows"}, {"op": "layer", "name": "msaa"}])
	var shaded := await _views()
	await play([{"op": "layer", "name": "shadows", "mode": "off"}])
	var bare := await _views()
	for i in VIEWS.size():
		var what: String = VIEWS[i][0]
		var found := _marks(shaded[i], bare[i])
		print("%s: %s" % [what, found])
		check(found.face > 10000, "%s fills the view with stone: %d pixels of face" % [what, found.face])
		check(found.sunlit > 0.7 * found.face, "%s stands in the sun: %d of %d pixels" % [what, found.sunlit, found.face])
		check(found.sunlit < 0.99 * found.face, "%s has shadows across it: %d of %d pixels clear" % [what, found.sunlit, found.face])
		check(found.marks < 0.004 * found.face, "the sun's shadows lay no lines or teeth on %s's sunlit stones: %d of %d pixels" % [what, found.marks, found.face])
	finish()
