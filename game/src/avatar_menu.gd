class_name AvatarMenu
extends RefCounted

## The worn avatar's expression menu as its model authors it, setting the evaluation core's expression parameters.
## A control is `{name, type, parameter, value, axes, controls, icon}`: type toggle, button, submenu, twoAxis,
## fourAxis or radial; `axes` its sub-parameters, up, right, down, left for a puppet.

const TYPES := {"toggle": "toggle", "button": "button", "subMenu": "submenu", "twoAxisPuppet": "twoAxis", "fourAxisPuppet": "fourAxis", "radialPuppet": "radial"}

var menu: Array = []
## The core's, its animator's drivers included.
var values: Dictionary:
	get:
		return _evaluator.parameters()
var definitions := {}
var opened: Array[Dictionary] = []
var revision := 0
## Buttons held for one evaluated frame.
var pulses := {}
## The model's textures by index, as controls name their icons.
var icons: Array
var _evaluator: AvatarEvaluator


func _init(model: Dictionary, evaluator: AvatarEvaluator, textures: Array) -> void:
	_evaluator = evaluator
	icons = textures
	for p: Dictionary in model.get("parameters", []):
		var kind: String = (p.default as Dictionary).keys()[0]
		definitions[p.name] = {"type": kind, "saved": p.saved, "default": float((p.default as Dictionary)[kind])}
	menu = _controls(model.get("menu", {}).get("controls", []))


static func _controls(controls: Array) -> Array:
	var out := []
	for c: Dictionary in controls:
		var kind: Dictionary = c.kind
		var axes: Array = kind.get("subParameters", [kind.get("subParameter")] if kind.has("subParameter") else [])
		out.append({"name": c.name, "type": TYPES[kind.type], "parameter": kind.get("parameter", ""), "value": float(kind.value),
			"axes": axes.map(func(a: Variant) -> String: return a if a is String else ""), "icon": int(c.get("icon", -1)),
			"controls": _controls(kind.get("subMenu", {}).get("controls", []))})
	return out


func put(key: String, value: float) -> void:
	put_all({key: value})


func put_all(chosen: Dictionary) -> void:
	# The core lists every one of its parameters, thousands in some avatars.
	var now := values
	for key: String in chosen:
		if not definitions.has(key) or not is_finite(chosen[key]):
			continue
		var value := _typed(key, chosen[key])
		if not is_equal_approx(now.get(key, NAN), value):
			revision += 1
			_evaluator.set_parameter(key, value)


## Ends the buttons pressed before the frame just evaluated.
func evaluated() -> void:
	for key: String in pulses.keys():
		pulses[key] -= 1
		if pulses[key] < 0:
			pulses.erase(key)
			put(key, 0.0)


func saved() -> Dictionary:
	return _evaluator.saved()


func restore(saved_values: Dictionary) -> void:
	pulses.clear()
	var chosen := {}
	for key: String in definitions:
		var kept: Variant = saved_values.get(key) if definitions[key].saved else null
		chosen[key] = kept if (kept is float or kept is int) and is_finite(kept) else definitions[key].default
	put_all(chosen)


func reset() -> void:
	close()
	restore({})


func active(control: Dictionary) -> bool:
	return control.parameter != "" and is_equal_approx(values.get(control.parameter, 0.0), _typed(control.parameter, control.value))


func activate(control: Dictionary) -> void:
	var key: String = control.parameter
	match control.type:
		"toggle": put(key, 0.0 if active(control) else control.value)
		"button":
			put(key, control.value)
			pulses[key] = 0
		_:
			opened.append(control)
			put(key, control.value)


func back() -> bool:
	if opened.is_empty():
		return false
	put(opened.pop_back().parameter, 0.0)
	return true


func controls() -> Array:
	for c in range(opened.size() - 1, -1, -1):
		if opened[c].type == "submenu":
			return opened[c].controls
	return menu


func turning() -> Dictionary:
	return opened.back() if not opened.is_empty() and opened.back().type != "submenu" else {}


func close() -> void:
	while not opened.is_empty():
		back()


func puppet(control: Dictionary, stick: Vector2, radial: float) -> void:
	var axes: Array = control.axes
	var v: Array = [clampf(radial, 0.0, 1.0)]
	if control.type == "twoAxis":
		v = [stick.x, stick.y]
	elif control.type == "fourAxis":
		v = [maxf(stick.y, 0), maxf(stick.x, 0), maxf(-stick.y, 0), maxf(-stick.x, 0)]
	for i in mini(axes.size(), v.size()):
		put(axes[i], v[i])


func _typed(key: String, value: float) -> float:
	match definitions.get(key, {}).get("type", "float"):
		"bool": return 1.0 if value != 0.0 else 0.0
		"int": return clampf(int(value), 0, 255)
	return clampf(value, -1.0, 1.0)
