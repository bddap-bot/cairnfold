extends "res://../tests/support/suite.gd"

## The buffers a flat view draws into at each of the ladder's scales and sample counts (scripts/engine.patch).

const SIZE := Vector2i(1280, 800)

var view := SubViewport.new()


func _run() -> void:
	view.size = SIZE
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.add_child(Camera3D.new())
	root.add_child(view)
	var first := await _drawn(Quality.ladder[0])
	var primed: Array[int] = []
	for step: Quality.Step in Quality.ladder:
		primed.append(await _drawn(step))
	check(primed.max() > first, "each new scale and sample count takes memory of its own: %d over %d" % [primed.max(), first])
	var again: Array[int] = []
	for step: Quality.Step in Quality.ladder:
		again.append(await _drawn(step))
	check(again.min() == again.max(), "a step to buffers drawn into before makes and frees none: %s" % [again])
	view.size = SIZE / 2
	await _drawn(Quality.ladder[0])
	view.size = SIZE
	check(await _drawn(Quality.ladder[0]) == first, "a view that changes size keeps none of the old one's")
	finish()


## Texture memory once the view has been drawn at `step`; what a frame frees goes some frames later.
func _drawn(step: Quality.Step) -> int:
	view.msaa_3d = step.msaa
	view.scaling_3d_scale = step.scale_3d * step.render_scale
	for i in 6:
		await process_frame
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)
