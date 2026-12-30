class_name StylePass
extends CompositorEffect

## Draws a photo style over a camera's finished view, before tonemapping: the view through `tone`, its strokes laid
## first where `reach` is above zero: daubs of paint on a grid fixed to the picture where the camera draws one view, or
## Kuwahara's flat patches where it draws the eyes' two, since a grid fixed to each eye's screen would float apart from
## what both eyes see. The mobile renderer gives effects no storage images, so it draws through a copy.

## What a draw does, each by a pipeline of its own (photo_style.glsl's DRAW).
enum Draw { COPY, BOXES, TONE, KUWAHARA, DAUBS }

## Texels of the view between the centres of neighbouring Kuwahara boxes.
const BOX_SPACING := 2
## Kuwahara's shortest reach, which binds over the eyes at the ladder's lowest render sizes.
const STROKE_TEXELS := 8.0
## A daub's width: on the camera's screen, about two and a half of its texels to an eye pixel, four eye pixels.
const DAUB_TEXELS := 10.0

## `tone[i]` weighs linear rgb into output channel i.
var tone := Basis.IDENTITY
## Of the view's height, Kuwahara's reach; above zero, the view is painted.
var reach := 0.0
## Above zero, the toned light `t`, twice white being 1, is lifted toward white, drawn as t(1 + lift)/(t + lift): the smaller, the stronger.
var lift := 0.0
## Where this view's top left corner lies in its picture, in texels: a photo's tiles lay one picture's daubs.
var origin := Vector2.ZERO

## Its own: its camera's view, or over the eyes Kuwahara's boxes.
var _copy: RID
var _copy_size := Vector2i.ZERO
var _copy_format := -1

## Shared by every pass, freed with the last.
static var _users := 0
static var _rd: RenderingDevice
static var _shader: RID
static var _sampler: RID
## [framebuffer format, Draw] -> pipeline.
static var _pipelines := {}


func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	access_resolved_color = true
	_users += 1
	if _users == 1:
		RenderingServer.call_on_render_thread(_start)


static func _start() -> void:
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		return
	_shader = _rd.shader_create_from_spirv((preload("res://src/photo_style.glsl") as RDShaderFile).get_spirv())
	var s := RDSamplerState.new()
	s.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	s.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	s.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	s.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	_sampler = _rd.sampler_create(s)


func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE:
		return
	_users -= 1
	RenderingServer.call_on_render_thread(_free.bind(_copy, _users == 0))


static func _free(copy: RID, last: bool) -> void:
	if _rd == null:
		return
	var rids: Array[RID] = [copy]
	if last:
		rids.append_array(_pipelines.values())
		rids.append_array([_sampler, _shader])
		_pipelines.clear()
		_sampler = RID()
		_shader = RID()
	for rid in rids:
		if rid.is_valid():
			_rd.free_rid(rid)


## Lets go of its copy while its camera draws plain.
func rest() -> void:
	var copy := _copy
	_copy = RID()
	_copy_size = Vector2i.ZERO
	RenderingServer.call_on_render_thread(_free.bind(copy, false))


func _render_callback(_type: int, data: RenderData) -> void:
	if _rd == null or not _shader.is_valid():
		return
	var buffers := data.get_render_scene_buffers() as RenderSceneBuffersRD
	if buffers == null:
		return
	var size := buffers.get_internal_size()
	if size.x == 0 or size.y == 0:
		return
	var styled := PackedFloat32Array()
	for row in 3:
		var v: Vector3 = tone[row]
		styled.append_array([v.x, v.y, v.z, 0.0])
	var drawn := Draw.TONE if reach <= 0.0 else Draw.DAUBS if buffers.get_view_count() == 1 else Draw.KUWAHARA
	var boxed := drawn == Draw.KUWAHARA
	var texels := maxf(reach * size.y, STROKE_TEXELS)
	styled.append_array([texels / size.x, texels / size.y, lift, 0.0])
	styled.append_array([DAUB_TEXELS, origin.x, origin.y, 0.0])
	var push := styled.to_byte_array()
	for view in buffers.get_view_count():
		var colour := buffers.get_color_layer(view)
		if boxed:
			_keep_copy((size + Vector2i.ONE * (BOX_SPACING - 1)) / BOX_SPACING, RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT)
		else:
			_keep_copy(size, _rd.texture_get_format(colour).format)
		_draw(colour, _copy, push, Draw.BOXES if boxed else Draw.COPY)
		_draw(_copy, colour, push, drawn)


func _keep_copy(size: Vector2i, format: int) -> void:
	if _copy.is_valid() and size == _copy_size and format == _copy_format:
		return
	if _copy.is_valid():
		_rd.free_rid(_copy)
	var f := RDTextureFormat.new()
	f.width = size.x
	f.height = size.y
	f.format = format as RenderingDevice.DataFormat
	f.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_COLOR_ATTACHMENT_BIT
	_copy = _rd.texture_create(f, RDTextureView.new())
	_copy_size = size
	_copy_format = format


func _draw(from: RID, to: RID, push: PackedByteArray, draw: Draw) -> void:
	var fb := FramebufferCacheRD.get_cache_multipass([to], [], 1)
	var format := _rd.framebuffer_get_format(fb)
	var key := [format, draw]
	if not _pipelines.has(key):
		var blend := RDPipelineColorBlendState.new()
		blend.attachments = [RDPipelineColorBlendStateAttachment.new()]
		var constant := RDPipelineSpecializationConstant.new()
		constant.constant_id = 0
		constant.value = draw
		_pipelines[key] = _rd.render_pipeline_create(_shader, format, RenderingDevice.INVALID_FORMAT_ID, RenderingDevice.RENDER_PRIMITIVE_TRIANGLES,
			RDPipelineRasterizationState.new(), RDPipelineMultisampleState.new(), RDPipelineDepthStencilState.new(), blend, 0, 0, [constant])
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	u.binding = 0
	u.add_id(_sampler)
	u.add_id(from)
	var list := _rd.draw_list_begin(fb, RenderingDevice.DRAW_IGNORE_COLOR_ALL)
	_rd.draw_list_bind_render_pipeline(list, _pipelines[key])
	_rd.draw_list_bind_uniform_set(list, UniformSetCacheRD.get_cache(_shader, 0, [u]), 0)
	_rd.draw_list_set_push_constant(list, push, push.size())
	_rd.draw_list_draw(list, false, 1, 3)
	_rd.draw_list_end()
