extends Control

const STAGE_SCENE := "res://scenes/Stage.tscn"
const ARENA_SCENE := "res://scenes/Main.tscn"
const SHOP_SCENE := "res://scenes/Shop.tscn"
const TUTORIAL_SCENE := "res://scenes/Tutorial.tscn"
const RECORDS_SCENE := "res://scenes/Records.tscn"

var hero_buttons: Dictionary = {}
var hero_hint: Label
var profile_message: Label
var portrait: TextureRect
var wallet: Label

func _ready() -> void:
	theme = GameStyle.make_theme()
	resized.connect(queue_redraw)

	portrait = TextureRect.new()
	portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(portrait)
	portrait.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	portrait.offset_left = -552
	portrait.offset_right = -138
	portrait.offset_top = -117
	portrait.offset_bottom = 276

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 13)
	content.position = Vector2(100, 118)
	content.custom_minimum_size.x = 466
	add_child(content)
	content.add_child(GameStyle.label("ARENA SLASH", 57))
	wallet = GameStyle.label("Coins  %d" % Profile.coins, 19, GameStyle.AMBER)
	content.add_child(wallet)
	Profile.coins_changed.connect(_update_wallet)
	var hero_row := HBoxContainer.new()
	hero_row.add_theme_constant_override("separation", 10)
	content.add_child(hero_row)
	var group := ButtonGroup.new()
	_add_hero_button(hero_row, group, Profile.SAMURAI, "Samurai")
	_add_hero_button(hero_row, group, Profile.ONMYOJI, "Onmyōji")
	hero_hint = GameStyle.label("", 15, GameStyle.MUTED)
	content.add_child(hero_hint)
	var gap := Control.new()
	gap.custom_minimum_size.y = 3
	content.add_child(gap)
	var stage := GameStyle.button("Stage  /  Scrolling survival", _launch.bind(STAGE_SCENE))
	var arena := GameStyle.button("Arena  /  Endless waves", _launch.bind(ARENA_SCENE))
	for choice in [stage, arena]:
		choice.alignment = HORIZONTAL_ALIGNMENT_LEFT
		choice.custom_minimum_size.y = 47
		content.add_child(choice)
	var practice := HBoxContainer.new()
	practice.add_theme_constant_override("separation", 10)
	content.add_child(practice)
	_add_link(practice, "Tutorial", _launch.bind(TUTORIAL_SCENE))
	_add_link(practice, "Records", _launch.bind(RECORDS_SCENE))
	var extras := HBoxContainer.new()
	extras.add_theme_constant_override("separation", 10)
	content.add_child(extras)
	_add_link(extras, "Shop & wardrobe", _launch.bind(SHOP_SCENE))
	_add_link(extras, "Quit game", _quit_game)
	profile_message = GameStyle.label("", 15, GameStyle.AMBER)
	content.add_child(profile_message)
	_refresh_hero()
	stage.grab_focus()

func _add_hero_button(parent: HBoxContainer, group: ButtonGroup, key: StringName, title: String) -> void:
	var choice := GameStyle.button(title, _select_hero.bind(key))
	choice.toggle_mode = true
	choice.button_group = group
	choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(choice)
	hero_buttons[key] = choice

func _select_hero(hero: StringName) -> void:
	var result := Profile.select_hero(hero)
	profile_message.text = "" if result == OK else "Could not save hero selection."
	_refresh_hero()

func _refresh_hero() -> void:
	var hero := Profile.selected_hero
	var button: Button = hero_buttons[hero]
	button.set_pressed_no_signal(true)
	if hero == Profile.ONMYOJI:
		hero_hint.text = "LMB  Cast at fixed range    Hold RMB  Slow fall    E  Blink"
	else:
		hero_hint.text = "LMB  Chain slashes    RMB  Heavy strike"
	var sheet := Profile.equipped_sheet(hero)
	if sheet == null:
		sheet = Profile.base_sheet(hero)
	var atlas := AtlasTexture.new()
	atlas.atlas = sheet
	atlas.region = Rect2(0, 0, 64, 64)
	portrait.texture = atlas

func _update_wallet(total: int) -> void:
	wallet.text = "Coins  %d" % total

func _add_link(row: HBoxContainer, title: String, action: Callable) -> void:
	var button := GameStyle.button(title, action)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(button)

func _launch(path: String) -> void:
	get_tree().change_scene_to_file(path)

func _quit_game() -> void:
	get_tree().quit()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), GameStyle.INK)
	var center := size * Vector2(0.73, 0.45)
	var pixel := 8
	var radius := 117.0
	for row in range(-14, 15):
		var half := floori(sqrt(radius * radius - pow(row * pixel, 2)) / pixel) * pixel
		var band := Color("#e47f65") if row < 5 else Color("#b95656")
		draw_rect(Rect2(center + Vector2(-half, row * pixel), Vector2(half * 2, pixel)), band)

	for layer in range(3):
		var skyline := [Color("#243745"), Color("#192b37"), Color("#13222c")]
		for tower in range(15):
			var x := size.x * 0.42 + tower * 58 - layer * 21
			var width := 28 + (tower * 19 + layer * 13) % 47
			var height := 112 + (tower * 43 + layer * 37) % 139 + layer * 19
			var base := size.y * 0.68 + layer * 45
			var y := base - height
			draw_rect(Rect2(x, y, width, size.y - y), skyline[layer])
			if tower % 3 != layer:
				var light := GameStyle.TEAL.darkened(0.3 + layer * 0.13)
				draw_rect(Rect2(x + 8, y + 16, 5, 12), light)
				draw_rect(Rect2(x + 8, y + 35, 5, 8), light)
	draw_rect(Rect2(size.x * 0.42, size.y * 0.82, size.x * 0.58, 3), Color("#46575b"))
