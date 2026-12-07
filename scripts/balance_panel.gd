extends Control

signal closed

const ENEMY_SETTINGS := {
	"melee_speed": ["Melee speed", "px/s"],
	"ranged_speed": ["Ranged speed", "px/s"],
	"bomber_speed": ["Bomber speed", "px/s"],
	"melee_count": ["Starting melee", ""],
	"ranged_count": ["Starting ranged", ""],
	"bomber_count": ["Starting bombers", ""],
	"melee_growth": ["Melee growth / wave", ""],
	"ranged_growth": ["Ranged growth / wave", ""],
	"bomber_growth": ["Bomber growth / wave", ""],
	"shielded_enemy_chance": ["Enemy shield chance (0–1)", ""],
}

const WAVE_SETTINGS := {
	"spawn_interval": ["Time between spawns", "s"],
	"wave_rest": ["Time between waves", "s"],
	"living_cap": ["Max live enemies (0 = unlimited)", ""],
	"opening_groups": ["Groups per opening room", ""],
	"high_alert_percent": ["High-alert endless spawns", "%"],
	"awareness_debug": ["Show sight and search markers", ""],
	"attack_speed": ["Player attack speed", "×"],
	"anticipation_speed_threshold": ["One-frame anticipation at", "×"],
	"shield_pickups_enabled": ["Shield pickups", ""],
	"shield_durability": ["Shield durability (hits)", ""],
	"shield_grace": ["Grace after an absorbed hit", "s"],
}

const HERO_SETTINGS := {
	"samurai_speed": ["Samurai move speed", "px/s"],
	"samurai_sprint_speed": ["Samurai sprint speed", "px/s"],
	"onmyoji_speed": ["Onmyōji move speed", "px/s"],
	"onmyoji_sprint_speed": ["Onmyōji sprint speed", "px/s"],
	"spell_distance": ["Spell distance", "px"],
	"spell_radius": ["Spell blast radius", "px"],
	"spell_cooldown": ["Spell cooldown", "s"],
	"levitate_fall_speed": ["Levitate fall speed", "px/s"],
	"levitate_duration": ["Levitate time per jump", "s"],
	"blink_distance": ["Blink distance", "px"],
	"blink_cooldown": ["Blink cooldown", "s"],
}

const REWARD_SETTINGS := {
	"melee_coins": ["Melee kill", ""],
	"shielded_coins": ["Shielded melee kill", ""],
	"ranged_coins": ["Marksman kill", ""],
	"bomber_coins": ["Bomber kill", ""],
}

var scrolling: bool
var tuning: RunTuning
var editors: Dictionary = {}
var save_status: Label
var resume: Button
var paused_before_open := false
var dirty := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = GameStyle.make_theme()

func setup(is_stage: bool, settings: RunTuning) -> void:
	scrolling = is_stage
	tuning = settings

	var backdrop := ColorRect.new()
	backdrop.color = Color("#081119e0")
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 44)
	margin.add_theme_constant_override("margin_right", 44)
	margin.add_theme_constant_override("margin_top", 36)
	margin.add_theme_constant_override("margin_bottom", 36)

	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", GameStyle.box(GameStyle.INK, GameStyle.BORDER, 22))
	margin.add_child(panel)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 14)
	panel.add_child(content)
	content.add_child(GameStyle.label("%s Balance" % ("Stage" if scrolling else "Arena"), 30))
	content.add_child(GameStyle.label("Speeds apply on resume. Starting counts and growth apply to the next endless wave.", 15, GameStyle.MUTED))

	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.add_theme_stylebox_override("panel", GameStyle.box(GameStyle.INK, GameStyle.BORDER, 12))
	tabs.add_theme_stylebox_override("tab_selected", GameStyle.box(GameStyle.PANEL, GameStyle.TEAL, 8))
	tabs.add_theme_stylebox_override("tab_unselected", GameStyle.box(GameStyle.INK, GameStyle.BORDER, 8))
	content.add_child(tabs)
	var encounters := _tab_columns(tabs, "Encounters")
	_build_column(encounters, "Ninja soldiers", ENEMY_SETTINGS)
	_build_column(encounters, "Wave pacing and defense", WAVE_SETTINGS)
	var rewards := _tab_columns(tabs, "Heroes and coins")
	_build_column(rewards, "Movement and spells", HERO_SETTINGS)
	_build_column(rewards, "Coins per enemy defeated", REWARD_SETTINGS)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	content.add_child(footer)
	footer.add_child(GameStyle.button("Restore defaults", _restore_defaults))
	save_status = GameStyle.label("", 14, GameStyle.AMBER)
	save_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(save_status)
	resume = GameStyle.button("Save & resume", _close)
	footer.add_child(resume)

func open() -> void:
	if visible or get_tree().paused or not Balance.can_edit():
		return
	paused_before_open = get_tree().paused
	get_tree().paused = true
	show()
	resume.grab_focus()

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if (event.keycode == KEY_F2 and (visible or not get_tree().paused)) or (visible and event.keycode == KEY_ESCAPE):
			get_viewport().set_input_as_handled()
			if visible:
				_close()
			else:
				open()

func _tab_columns(tabs: TabContainer, title: String) -> HBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	var columns := HBoxContainer.new()
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 32)
	scroll.add_child(columns)
	return columns

func _build_column(parent: HBoxContainer, title: String, layout: Dictionary) -> void:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 3)
	parent.add_child(column)
	column.add_child(GameStyle.label(title, 20, GameStyle.TEAL))

	for property in tuning.setting_properties():
		var key := String(property.name)
		if not layout.has(key) or (key == "opening_groups" and not scrolling):
			continue
		var row := HBoxContainer.new()
		row.custom_minimum_size.y = 31
		column.add_child(row)
		var description: Array = layout[key]
		var caption := GameStyle.label(description[0])
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(caption)

		if property.type == TYPE_BOOL:
			var toggle := CheckButton.new()
			toggle.button_pressed = tuning.get(key)
			row.add_child(toggle)
			editors[key] = toggle
			toggle.toggled.connect(_set_bool.bind(key))
		else:
			var bounds := String(property.hint_string).split(",")
			var input := SpinBox.new()
			input.min_value = float(bounds[0])
			input.max_value = float(bounds[1])
			input.step = float(bounds[2])
			input.custom_minimum_size.x = 112
			input.suffix = description[1]
			input.set_value_no_signal(tuning.get(key))
			row.add_child(input)
			editors[key] = input
			input.value_changed.connect(_set_number.bind(key, property.type == TYPE_INT))

func _set_number(value: float, key: String, whole: bool) -> void:
	if whole:
		tuning.set(key, roundi(value))
	else:
		tuning.set(key, value)
	dirty = true

func _set_bool(value: bool, key: String) -> void:
	tuning.set(key, value)
	dirty = true

func _restore_defaults() -> void:
	var saved := Balance.restore_defaults(scrolling)
	for key in editors:
		var input: Control = editors[key]
		if input is SpinBox:
			input.set_value_no_signal(tuning.get(key))
		elif input is CheckButton:
			input.set_pressed_no_signal(tuning.get(key))
	dirty = saved != OK
	save_status.text = "Defaults restored" if saved == OK else "Could not save settings"

func _close() -> void:
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit:
		for input in editors.values():
			if input is SpinBox and input.get_line_edit() == focus:
				input.apply()
				break
	if dirty and Balance.save_settings() != OK:
		save_status.text = "Could not save settings. See the Godot output."
		push_warning("Could not save the Arena Slash balance preset.")
		resume.text = "Resume anyway"
		dirty = false
		return
	dirty = false
	save_status.text = ""
	resume.text = "Save & resume"
	hide()
	get_tree().paused = paused_before_open
	closed.emit()
