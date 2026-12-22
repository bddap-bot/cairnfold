extends "res://../tests/support/suite.gd"

## The shader baker compiles only shaders in exported materials and the game builds its own in code, so without
## this list a fresh install compiles them on the headset as it loads. `scripts/shaders.sh` rewrites it.

const LIST := "res://shaders.tres"
const RenderState = preload("res://addons/avatar_workshop/render_state.gd")


func _run() -> void:
	boot_main()
	await frames(4)
	var made := {}
	for path in _shader_files("res://"):
		var m := ShaderMaterial.new()
		m.shader = load(path)
		made[key(m)] = m
	_gather(root, made, {})
	_avatar_gltf(made)
	if "--write" in OS.get_cmdline_user_args():
		var list := Resource.new()
		var keys := made.keys()
		keys.sort()
		list.set_meta("materials", keys.map(func(k: String) -> Material: return _bare(made[k])))
		check(ResourceSaver.save(list, LIST) == OK, "writes %s" % LIST)
	else:
		var listed := {}
		for m: Material in load(LIST).get_meta("materials"):
			listed[key(m)] = true
		for k: String in made:
			check(listed.has(k), "%s lacks %s; run scripts/shaders.sh" % [LIST, k])
		for k: String in listed:
			check(made.has(k), "%s lists %s, which the game no longer makes; run scripts/shaders.sh" % [LIST, k])
	finish()


## A BaseMaterial3D keys on every int and bool it stores, since its shader code is built from some of them.
static func key(m: Material) -> String:
	if m is ShaderMaterial:
		return "shader " + m.shader.resource_path
	var parts := [m.get_class()]
	for p in _switches(m):
		parts.append("%s=%s" % [p, m.get(p)])
	return " ".join(parts)


static func _switches(m: Material) -> PackedStringArray:
	var out := PackedStringArray()
	for p in m.get_property_list():
		if p.usage & PROPERTY_USAGE_STORAGE and p.type in [TYPE_INT, TYPE_BOOL] and p.name not in ["render_priority", "resource_local_to_scene"]:
			out.append(p.name)
	out.sort()
	return out


static func _bare(m: Material) -> Material:
	if m is ShaderMaterial:
		var s := ShaderMaterial.new()
		s.shader = m.shader
		return s
	var b: Material = ClassDB.instantiate(m.get_class())
	for p in _switches(m):
		b.set(p, m.get(p))
	return b


## The avatar materials of each culling and transparency a glTF material takes, whole with and without normal maps and
## emission and plain (`AvatarImport.plain`), each sampled through every filter `RenderState.texture_filter` gives up to
## the anisotropy the project's viewports use.
static func _avatar_gltf(made: Dictionary) -> void:
	var filters := {}
	var most := 1 << int(ProjectSettings.get_setting("rendering/textures/default_filters/anisotropic_filtering_level"))
	for nearest in 2:
		for one_level in 2:
			for anisotropy in range(1, most + 1):
				filters[RenderState.texture_filter(Vector3i(nearest, one_level, anisotropy))] = true
	for cull in [BaseMaterial3D.CULL_BACK, BaseMaterial3D.CULL_DISABLED]:
		for transparency in [BaseMaterial3D.TRANSPARENCY_DISABLED, BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, BaseMaterial3D.TRANSPARENCY_ALPHA]:
			for filter: BaseMaterial3D.TextureFilter in filters:
				for look: Array in [[false, false, false], [true, false, false], [false, true, false], [true, true, false], [false, false, true]]:
					var m := StandardMaterial3D.new()
					m.cull_mode = cull
					m.transparency = transparency
					m.normal_enabled = look[0]
					m.emission_enabled = look[1]
					AvatarImport._in_garden(m)
					if look[2]:
						AvatarImport.plain(m)
					m.texture_filter = filter
					made[key(m)] = m


static func _shader_files(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for d in DirAccess.get_directories_at(dir):
		if not d.begins_with("."):
			out.append_array(_shader_files(dir.path_join(d)))
	for f in DirAccess.get_files_at(dir):
		if f.get_extension() == "gdshader":
			out.append(dir.path_join(f))
	return out


static func _gather(o: Variant, made: Dictionary, seen: Dictionary) -> void:
	if o is Node:
		for c: Node in o.get_children(true):
			_gather(c, made, seen)
	if o is Object:
		if seen.has(o):
			return
		seen[o] = true
		if o is ShaderMaterial and o.shader != null and o.shader.resource_path != "" or o is BaseMaterial3D:
			made[key(o)] = o
		for p in o.get_property_list():
			if p.type in [TYPE_OBJECT, TYPE_ARRAY, TYPE_DICTIONARY] and p.usage & PROPERTY_USAGE_STORAGE:
				_gather(o.get(p.name), made, seen)
	elif o is Array:
		for v in o:
			_gather(v, made, seen)
	elif o is Dictionary:
		for v in o.values():
			_gather(v, made, seen)
