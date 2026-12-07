extends Control

const MENU := "res://scenes/Menu.tscn"

var current_hero: StringName
var hero_buttons: Dictionary[StringName, Button] = {}
var wallet: Label
var status: Label
var list: VBoxContainer
var file_dialog: FileDialog
var refresh_queued := false

func _ready() -> void:
	current_hero = Profile.selected_hero
	theme = GameStyle.make_theme()
	_build()
	Profile.coins_changed.connect(_on_coins_changed)
	Profile.wardrobe_changed.connect(_queue_refresh)
	_refresh()
	hero_buttons[current_hero].grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not file_dialog.visible:
		get_viewport().set_input_as_handled()
		_back()

func _build() -> void:
	var background := ColorRect.new()
	background.color = GameStyle.INK
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margins := MarginContainer.new()
	margins.add_theme_constant_override("margin_left", 88)
	margins.add_theme_constant_override("margin_right", 88)
	margins.add_theme_constant_override("margin_top", 38)
	margins.add_theme_constant_override("margin_bottom", 34)
	add_child(margins)
	margins.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 15)
	margins.add_child(page)

	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 18)
	page.add_child(heading)
	var title := GameStyle.label("Wardrobe & shop", 40)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	wallet = GameStyle.label("", 21, GameStyle.AMBER)
	heading.add_child(wallet)
	heading.add_child(GameStyle.button("Back", _back))

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	page.add_child(tabs)
	var group := ButtonGroup.new()
	for hero in Profile.HEROES:
		var caption := "Samurai" if hero == Profile.SAMURAI else "Onmyōji"
		var tab := GameStyle.button(caption, _show_hero.bind(hero))
		tab.custom_minimum_size.x = 144
		tab.toggle_mode = true
		tab.button_group = group
		tabs.add_child(tab)
		hero_buttons[hero] = tab
	var tab_spacer := Control.new()
	tab_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(tab_spacer)
	tabs.add_child(GameStyle.button("Import PNG", _open_import))

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	list = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 9)
	scroll.add_child(list)

	status = GameStyle.label("Custom sheets use a 512 × 512 PNG with 64 × 64 cells.", 16, GameStyle.MUTED)
	page.add_child(status)

	file_dialog = FileDialog.new()
	file_dialog.title = "Import a 512 × 512 hero sheet"
	file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	file_dialog.filters = PackedStringArray(["*.png ; PNG sprite sheets"])
	file_dialog.file_selected.connect(_import)
	add_child(file_dialog)

func _show_hero(hero: StringName) -> void:
	current_hero = hero
	status.text = "Custom sheets use a 512 × 512 PNG with 64 × 64 cells."
	_queue_refresh()

func _on_coins_changed(_total: int) -> void:
	_queue_refresh()

func _queue_refresh() -> void:
	if refresh_queued:
		return
	refresh_queued = true
	_refresh.call_deferred()

func _refresh() -> void:
	refresh_queued = false
	wallet.text = "%d coins" % Profile.coins
	hero_buttons[current_hero].set_pressed_no_signal(true)
	for row in list.get_children():
		list.remove_child(row)
		row.queue_free()
	_add_equippable(Profile.ORIGINAL, "Original", "Default appearance", Profile.base_sheet(current_hero))
	var local_sheet := Profile.local_sheet(current_hero)
	if local_sheet != null:
		_add_equippable(Profile.LOCAL, "Imported look", "Saved on this device", local_sheet)
	for offer in Profile.offers_for(current_hero):
		var sheet := offer.sheet()
		if offer.tender == CosmeticOffer.Tender.FUTURE_REAL_MONEY:
			_add_card(offer.title, "Future real-money offer", sheet, "Unavailable", Callable(), true)
		elif Profile.owns(offer.id):
			_add_equippable(offer.id, offer.title, "Owned", sheet)
		else:
			var can_buy := Profile.coins >= offer.coin_price and sheet != null
			var price := "Buy · %d coins" % offer.coin_price
			_add_card(offer.title, "Cosmetic", sheet, price, _purchase.bind(offer.id), not can_buy)

func _add_equippable(id: StringName, title: String, detail: String, sheet: Texture2D) -> void:
	var active := Profile.equipped_id(current_hero) == id
	_add_card(title, detail, sheet, "Equipped" if active else "Equip", _equip.bind(id), active)

func _add_card(title: String, detail: String, sheet: Texture2D, action: String, callback: Callable, disabled: bool) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", GameStyle.box(GameStyle.PANEL, GameStyle.BORDER, 11))
	list.add_child(card)
	var content := HBoxContainer.new()
	content.add_theme_constant_override("separation", 16)
	card.add_child(content)

	var preview := TextureRect.new()
	preview.custom_minimum_size = Vector2(76, 76)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if sheet != null:
		var tile := AtlasTexture.new()
		tile.atlas = sheet
		tile.region = Rect2(0, 0, 64, 64)
		preview.texture = tile
	content.add_child(preview)

	var labels := VBoxContainer.new()
	labels.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	labels.alignment = BoxContainer.ALIGNMENT_CENTER
	labels.add_child(GameStyle.label(title, 22))
	labels.add_child(GameStyle.label(detail, 15, GameStyle.MUTED))
	content.add_child(labels)

	var button := Button.new()
	button.text = action
	button.disabled = disabled
	button.custom_minimum_size = Vector2(176, 44)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if callback.is_valid():
		button.pressed.connect(callback)
	content.add_child(button)

func _purchase(id: StringName) -> void:
	var result := Profile.acquire(id)
	status.text = "Purchased. Select Equip to use it." if result == OK else "Purchase could not be completed."

func _equip(id: StringName) -> void:
	var result := Profile.equip(current_hero, id)
	status.text = "Appearance saved." if result == OK else "This appearance could not be equipped."

func _open_import() -> void:
	file_dialog.popup_centered_ratio(0.7)

func _import(path: String) -> void:
	var result := Profile.import_sheet(current_hero, path)
	if result == OK:
		status.text = "Imported and equipped."
	elif result in [ERR_INVALID_DATA, ERR_FILE_NOT_FOUND, ERR_CANT_OPEN]:
		status.text = "Choose a readable 512 × 512 PNG."
	else:
		status.text = "Could not save the custom appearance."

func _back() -> void:
	get_tree().change_scene_to_file(MENU)
