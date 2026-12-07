extends Node
## Autoload. Registers the input map in code so the project runs with zero
## manual setup in the editor. Runs before the main scene loads.

func _enter_tree() -> void:
	randomize()
	_ensure("move_left", [_key(KEY_A), _key(KEY_LEFT)])
	_ensure("move_right", [_key(KEY_D), _key(KEY_RIGHT)])
	_ensure("jump", [_key(KEY_W), _key(KEY_SPACE), _key(KEY_UP)])
	_ensure("move_down", [_key(KEY_S), _key(KEY_DOWN)])
	_ensure("attack_light", [_mb(MOUSE_BUTTON_LEFT)])
	_ensure("attack_heavy", [_mb(MOUSE_BUTTON_RIGHT)])
	_ensure("sprint", [_key(KEY_SHIFT)])
	_ensure("blink", [_key(KEY_E)])
	_ensure("restart", [_key(KEY_R), _key(KEY_ENTER), _key(KEY_KP_ENTER)])

func _ensure(action: String, events: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for e in events:
		InputMap.action_add_event(action, e)

func _key(code: int) -> InputEventKey:
	var e := InputEventKey.new()
	e.physical_keycode = code
	return e

func _mb(button: int) -> InputEventMouseButton:
	var e := InputEventMouseButton.new()
	e.button_index = button
	return e
