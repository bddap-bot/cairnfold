class_name ExpressionStore
extends Node

## One writer serializes snapshots; changing avatars cannot race a previous avatar's pending save.
const PATH := "user://expressions.json"
var loaded := false
var chosen := {}
var _task := -1
var _out := {}
var _dirty := false
var _menu: AvatarMenu
var _key := ""
var _revision := -1


func _ready() -> void:
	_task = WorkerThreadPool.add_task(func() -> void:
		var values: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else {}
		_out["values"] = values if values is Dictionary else {})


func wear(menu: AvatarMenu, key: String) -> void:
	_remember()
	_menu = menu
	_key = key
	_revision = -1
	if loaded:
		_restore()


func reset() -> void:
	if not loaded or not is_instance_valid(_menu):
		return
	_menu.reset()
	_revision = _menu.revision
	if chosen.erase(_key):
		_dirty = true


func _restore() -> void:
	if is_instance_valid(_menu):
		_menu.restore(chosen.get(_key, {}))
		_revision = _menu.revision


func _remember() -> void:
	if loaded and is_instance_valid(_menu) and _key != "" and _revision != _menu.revision:
		_revision = _menu.revision
		var values := _menu.saved()
		if chosen.get(_key, {}) != values:
			chosen[_key] = values
			_dirty = true


func _process(_delta: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		if not loaded:
			chosen = _out.values
			loaded = true
			_restore()
	_remember()
	if loaded and _dirty and _task < 0:
		_dirty = false
		var snapshot := JSON.stringify(chosen).to_utf8_buffer()
		_task = WorkerThreadPool.add_task(func() -> void: Main.replace_file(PATH, snapshot))


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
	_remember()
	if _dirty:
		Main.replace_file(PATH, JSON.stringify(chosen).to_utf8_buffer())
