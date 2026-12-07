extends Control

const MENU := "res://scenes/Menu.tscn"

var selected_hero: StringName
var hero_buttons: Dictionary[StringName, Button] = {}
var stage_labels: Dictionary[StringName, Label] = {}
var arena_labels: Dictionary[StringName, Label] = {}
var empty: Label


func _ready() -> void:
	theme = GameStyle.make_theme()
	selected_hero = Profile.selected_hero
	_build()
	_select_hero(selected_hero)
	hero_buttons[selected_hero].grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_back()


func _build() -> void:
	var background := ColorRect.new()
	background.color = GameStyle.INK
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margins := MarginContainer.new()
	for side in ["left", "right"]:
		margins.add_theme_constant_override("margin_" + side, 88)
	margins.add_theme_constant_override("margin_top", 54)
	margins.add_theme_constant_override("margin_bottom", 36)
	add_child(margins)
	margins.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 18)
	margins.add_child(page)

	var heading := HBoxContainer.new()
	page.add_child(heading)
	var title := GameStyle.label("Personal records", 44)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	var back := GameStyle.button("Main menu", _back)
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heading.add_child(back)

	var hero_row := HBoxContainer.new()
	hero_row.add_theme_constant_override("separation", 10)
	page.add_child(hero_row)
	var group := ButtonGroup.new()
	for hero: StringName in Profile.HEROES:
		var caption := "Onmyōji" if hero == Profile.ONMYOJI else String(hero).capitalize()
		var button := GameStyle.button(caption, _select_hero.bind(hero))
		button.custom_minimum_size.x = 142
		button.toggle_mode = true
		button.button_group = group
		hero_row.add_child(button)
		hero_buttons[hero] = button

	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 18)
	page.add_child(cards)
	_build_card(cards, "Stage", stage_labels, true)
	_build_card(cards, "Arena", arena_labels, false)

	empty = GameStyle.label("Finish a run to set your first record.", 18, GameStyle.AMBER)
	page.add_child(empty)
	var help := GameStyle.label(
		"Playing time excludes pauses, wave breaks, and results. Fastest opening ends when Stage’s third encounter clears.",
		16, GameStyle.MUTED
	)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(help)


func _build_card(parent: HBoxContainer, mode: String, labels: Dictionary[StringName, Label], stage: bool) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", GameStyle.box(GameStyle.PANEL, GameStyle.BORDER, 22))
	parent.add_child(card)
	var contents := VBoxContainer.new()
	contents.add_theme_constant_override("separation", 12)
	card.add_child(contents)
	contents.add_child(GameStyle.label(mode, 28, GameStyle.TEAL))
	_add_metric(contents, labels, &"wave", "Highest wave reached")
	_add_metric(contents, labels, &"survival", "Longest survival")
	if stage:
		_add_metric(contents, labels, &"opening", "Fastest opening")


func _add_metric(parent: VBoxContainer, labels: Dictionary[StringName, Label], key: StringName, caption: String) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var label := GameStyle.label(caption, 18, GameStyle.MUTED)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	var value := GameStyle.label("—", 23)
	row.add_child(value)
	labels[key] = value


func _select_hero(hero: StringName) -> void:
	selected_hero = hero
	hero_buttons[hero].set_pressed_no_signal(true)
	var stage := RunRecords.get_record(true, hero)
	var arena := RunRecords.get_record(false, hero)
	stage_labels[&"wave"].text = str(stage.wave) if stage.wave > 0 else "—"
	stage_labels[&"survival"].text = _time_or_missing(stage.survival)
	stage_labels[&"opening"].text = _time_or_missing(stage.opening)
	arena_labels[&"wave"].text = str(arena.wave) if arena.wave > 0 else "—"
	arena_labels[&"survival"].text = _time_or_missing(arena.survival)
	empty.visible = stage.wave == 0 and stage.opening == 0.0 and arena.wave == 0


func _time_or_missing(seconds: float) -> String:
	return RunRecords.format_time(seconds) if seconds > 0.0 else "—"


func _back() -> void:
	get_tree().change_scene_to_file(MENU)
