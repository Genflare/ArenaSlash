extends Control

var available := true

var _restart: Callable
var _leave: Callable
var _quit: Callable
var _pending: Callable
var _actions: VBoxContainer
var _confirmation: VBoxContainer
var _question: Label
var _resume: Button
var _cancel: Button
var _volume: HSlider
var _volume_label: Label
var _volume_edited := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = GameStyle.make_theme()
	_build()
	hide()

func configure(restart: Callable, leave: Callable, quit_game: Callable = Callable()) -> void:
	_restart = restart
	_leave = leave
	_quit = quit_game if quit_game.is_valid() else _quit_to_desktop

func open() -> void:
	if not available or visible or get_tree().paused:
		return
	get_tree().paused = true
	_volume.set_value_no_signal(CombatAudio.volume_percent)
	_update_volume_label(_volume.value)
	show()
	_show_actions()

func _input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel") or event.is_echo():
		return
	if visible:
		get_viewport().set_input_as_handled()
		if _confirmation.visible:
			_show_actions()
		else:
			_close()
	elif available and not get_tree().paused:
		get_viewport().set_input_as_handled()
		open()

func _build() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color("#080f17d6")
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 394
	panel.add_theme_stylebox_override("panel", GameStyle.box(GameStyle.INK, GameStyle.BORDER, 24))
	center.add_child(panel)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 15)
	panel.add_child(layout)
	layout.add_child(GameStyle.label("Paused", 35, GameStyle.TEAL))

	_actions = VBoxContainer.new()
	_actions.add_theme_constant_override("separation", 9)
	layout.add_child(_actions)
	_resume = GameStyle.button("Resume", _close)
	_actions.add_child(_resume)
	_actions.add_child(GameStyle.button("Restart", _request_end.bind("Restart this session?", 0)))
	_actions.add_child(GameStyle.button("Main menu", _request_end.bind("Leave this session?", 1)))
	_actions.add_child(GameStyle.button("Quit game", _request_end.bind("Quit Arena Slash?", 2)))

	var sound := HBoxContainer.new()
	sound.add_theme_constant_override("separation", 10)
	_actions.add_child(sound)
	_volume_label = GameStyle.label("", 15, GameStyle.MUTED)
	_volume_label.custom_minimum_size.x = 148
	sound.add_child(_volume_label)
	_volume = HSlider.new()
	_volume.max_value = 100
	_volume.step = 1
	_volume.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_volume.focus_mode = Control.FOCUS_ALL
	_volume.value_changed.connect(_on_volume_changed)
	sound.add_child(_volume)

	_confirmation = VBoxContainer.new()
	_confirmation.add_theme_constant_override("separation", 10)
	layout.add_child(_confirmation)
	_question = GameStyle.label("")
	_confirmation.add_child(_question)
	var options := HBoxContainer.new()
	options.add_theme_constant_override("separation", 9)
	_confirmation.add_child(options)
	_cancel = GameStyle.button("Cancel", _show_actions)
	var confirm := GameStyle.button("Confirm", _confirm_end)
	for button in [_cancel, confirm]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		options.add_child(button)
	_confirmation.hide()

func _request_end(title: String, option: int) -> void:
	match option:
		0:
			_pending = _restart
		1:
			_pending = _leave
		2:
			_pending = _quit
	_question.text = title
	_actions.hide()
	_confirmation.show()
	_cancel.grab_focus()

func _show_actions() -> void:
	_pending = Callable()
	_confirmation.hide()
	_actions.show()
	_resume.grab_focus()

func _confirm_end() -> void:
	var action := _pending
	_close()
	if action.is_valid():
		action.call()

func _close() -> void:
	if _volume_edited:
		CombatAudio.save_settings()
		_volume_edited = false
	hide()
	get_tree().paused = false

func _update_volume_label(value: float) -> void:
	_volume_label.text = "Sound effects  %d%%" % roundi(value)

func _on_volume_changed(value: float) -> void:
	CombatAudio.set_volume(value)
	_volume_edited = true
	_update_volume_label(value)

func _quit_to_desktop() -> void:
	get_tree().quit()
