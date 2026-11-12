extends Node
## Registra as ações de input em tempo de execução para não depender
## de configuração manual no project.godot.

func _ready() -> void:
	_add("move_forward", [KEY_W, KEY_UP])
	_add("move_back", [KEY_S, KEY_DOWN])
	_add("move_left", [KEY_A, KEY_LEFT])
	_add("move_right", [KEY_D, KEY_RIGHT])
	_add("jump", [KEY_SPACE])
	_add("sprint", [KEY_SHIFT])
	_add("interact", [KEY_E])
	_add("flashlight", [KEY_F])
	_add("pause", [KEY_ESCAPE])
	_add("fullscreen", [KEY_F11])
	_add("inventory", [KEY_TAB])
	_add("map", [KEY_M])
	_add("peek", [KEY_Q])
	_add("skip_time", [KEY_T])
	_add("quick_save", [KEY_F5])
	_add("quick_load", [KEY_F9])
	_add("restart", [KEY_R])
	_add_mouse("fire", MOUSE_BUTTON_LEFT)


func _add_mouse(action: StringName, button: MouseButton) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var event := InputEventMouseButton.new()
	event.button_index = button
	if not InputMap.action_has_event(action, event):
		InputMap.action_add_event(action, event)


func _add(action: StringName, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for key in keys:
		var event := InputEventKey.new()
		event.physical_keycode = key
		InputMap.action_add_event(action, event)
