extends Node2D

const PLAYER_SCENE := preload("res://scenes/Player.tscn")
const ENEMY := preload("res://scripts/enemy.gd")
const BALANCE_PANEL := preload("res://scripts/balance_panel.gd")
const PAUSE_MENU := preload("res://scripts/pause_menu.gd")
const MENU_SCENE := "res://scenes/Menu.tscn"
const SHOP_SCENE := "res://scenes/Shop.tscn"

@export var scrolling := false
@export var camera_bounds := Rect2i(-720, -260, 1440, 860)

@onready var spawn_point: Marker2D = $PlayerSpawn
@onready var wave_manager = $WaveManager

var tuning: RunTuning
var player
var time_alive := 0.0
var opening_time := 0.0
var opening_best := false
var records_eligible := true
var run_hero: StringName
var current_wave := 0
var defeats := 0
var coins_earned := 0
var pending_coins := 0
var running := true
var hud_wave: Label
var hud_count: Label
var hud_score: Label
var hud_opening_split: Label
var hud_shield: Label
var hud_coins: Label
var hud_blink: Label
var hud_status: Label
var hud_instruction: Label
var hud_enemy_hint: Label
var results: PanelContainer
var stats_summary: Label
var split_summary: Label
var record_summary: Label
var retry: Button
var pause_menu
var pause_button: Button

func _ready() -> void:
	tuning = Balance.for_mode(scrolling)
	run_hero = Profile.selected_hero
	records_eligible = Balance.matches_defaults(scrolling)
	_build_hud()
	_spawn_player()
	wave_manager.configure(tuning, scrolling)
	wave_manager.wave_started.connect(_on_wave_started)
	wave_manager.count_changed.connect(_on_count_changed)
	wave_manager.enemy_defeated.connect(_on_enemy_defeated)
	wave_manager.last_enemy_hint_changed.connect(_on_last_enemy_hint_changed)
	wave_manager.wave_cleared.connect(CombatAudio.play_ui.bind(&"wave_clear"))
	wave_manager.opening_cleared.connect(_on_opening_cleared)
	if wave_manager.has_signal("status_changed"):
		wave_manager.status_changed.connect(_on_status_changed)
	wave_manager.start()

func _spawn_player() -> void:
	player = PLAYER_SCENE.instantiate()
	player.tuning = tuning
	player.hero_id = run_hero
	player.cosmetic_texture = Profile.equipped_sheet(player.hero_id)
	player.position = to_local(spawn_point.global_position)
	add_child(player)
	player.died.connect(_on_player_died)
	player.shield_changed.connect(_on_shield_changed)
	_on_shield_changed(player.shield_charges)
	var camera: Camera2D = player.get_node("Camera2D")
	camera.limit_left = camera_bounds.position.x
	camera.limit_right = camera_bounds.end.x
	camera.limit_top = camera_bounds.position.y
	camera.limit_bottom = camera_bounds.end.y
	camera.reset_smoothing()

func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var root := Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = GameStyle.make_theme()
	canvas.add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var banner := PanelContainer.new()
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_theme_stylebox_override("panel", GameStyle.box(Color("#101b25ec"), GameStyle.BORDER, 12))
	root.add_child(banner)
	banner.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	banner.offset_left = 20
	banner.offset_right = -20
	banner.offset_top = 18
	banner.offset_bottom = 72

	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 22)
	banner.add_child(line)
	line.add_child(GameStyle.label("STAGE" if scrolling else "ARENA", 18, GameStyle.TEAL))
	line.add_child(GameStyle.label("Onmyōji" if run_hero == Profile.ONMYOJI else "Samurai", 17))
	hud_wave = GameStyle.label("Approach" if scrolling else "Wave 1")
	hud_count = GameStyle.label("Enemies  0", 17, GameStyle.MUTED)
	hud_score = GameStyle.label(RunRecords.format_time(0.0))
	hud_shield = GameStyle.label("Shield  0", 17, GameStyle.TEAL)
	hud_coins = GameStyle.label("Coins  %d" % Profile.coins, 17, GameStyle.AMBER)
	Profile.coins_changed.connect(_on_coins_changed)
	for label in [hud_wave, hud_count, hud_score, hud_shield, hud_coins]:
		line.add_child(label)
	if run_hero == Profile.ONMYOJI:
		hud_blink = GameStyle.label("Blink  E  Ready", 16, GameStyle.TEAL)
		line.add_child(hud_blink)
	hud_opening_split = GameStyle.label("", 15, GameStyle.MUTED)
	hud_opening_split.hide()
	line.add_child(hud_opening_split)
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(spacer)

	var lower := VBoxContainer.new()
	lower.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(lower)
	lower.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	lower.offset_left = 24
	lower.offset_right = -24
	lower.offset_top = -104
	lower.offset_bottom = -19
	hud_status = GameStyle.label("", 19, GameStyle.AMBER)
	hud_instruction = GameStyle.label("", 15)
	hud_enemy_hint = GameStyle.label("", 15, GameStyle.TEAL)
	hud_enemy_hint.hide()
	for label in [hud_status, hud_instruction, hud_enemy_hint]:
		label.add_theme_color_override("font_shadow_color", GameStyle.INK)
		label.add_theme_constant_override("shadow_outline_size", 5)
		lower.add_child(label)
	if scrolling:
		_on_status_changed("Enter the district", "Move right to begin.")
	else:
		var attacks := "Spell  LMB    Levitate  Hold RMB while falling    Blink  E" if run_hero == Profile.ONMYOJI else "Light  LMB    Heavy  RMB"
		_on_status_changed("Survive the arena", "Move  A / D    Jump  Space    Sprint  Shift    " + attacks)

	_build_results(root)
	pause_menu = PAUSE_MENU.new()
	pause_menu.name = "PauseMenu"
	root.add_child(pause_menu)
	pause_menu.configure(_restart, _mode_select, _quit_game)
	pause_button = GameStyle.button("Pause  Esc", pause_menu.open)
	pause_button.focus_mode = Control.FOCUS_NONE
	pause_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	line.add_child(pause_button)
	if Balance.can_edit():
		var balance_panel := BALANCE_PANEL.new()
		var balance_button := GameStyle.button("Balance  F2", balance_panel.open)
		balance_button.focus_mode = Control.FOCUS_NONE
		balance_button.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
		line.add_child(balance_button)
		root.add_child(balance_panel)
		balance_panel.setup(scrolling, tuning)
		balance_panel.closed.connect(_on_balance_closed)

func _build_results(root: Control) -> void:
	results = PanelContainer.new()
	results.add_theme_stylebox_override("panel", GameStyle.box(GameStyle.INK, GameStyle.AMBER, 18))
	root.add_child(results)
	results.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	results.offset_left = -295
	results.offset_right = 295
	results.offset_top = -256
	results.offset_bottom = -43
	results.hide()

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 9)
	results.add_child(layout)
	layout.add_child(GameStyle.label("Run ended", 30, GameStyle.AMBER))
	stats_summary = GameStyle.label("")
	layout.add_child(stats_summary)
	split_summary = GameStyle.label("", 16, GameStyle.MUTED)
	split_summary.hide()
	layout.add_child(split_summary)
	record_summary = GameStyle.label("", 16, GameStyle.TEAL)
	record_summary.hide()
	layout.add_child(record_summary)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	layout.add_child(actions)
	retry = GameStyle.button("Retry  R / Enter", _restart)
	var menu := GameStyle.button("Main menu", _mode_select)
	var shop := GameStyle.button("Shop & wardrobe", _shop)
	for button in [retry, menu, shop]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.add_child(button)

func _physics_process(delta: float) -> void:
	if running:
		if wave_manager.is_playing():
			time_alive += delta
			hud_score.text = RunRecords.format_time(time_alive)
		if hud_blink != null:
			_update_blink_hud()

func _update_blink_hud() -> void:
	var remaining: float = player.blink_cooldown_remaining
	var text := "Blink  E  Ready"
	var tint := GameStyle.TEAL
	if remaining > 0.0:
		text = "Blink  %.1f s" % (ceilf(remaining * 10.0) / 10.0)
		tint = GameStyle.MUTED
	if hud_blink.text != text:
		hud_blink.text = text
		hud_blink.add_theme_color_override("font_color", tint)

func _on_wave_started(wave: int) -> void:
	current_wave = wave
	hud_wave.text = "Wave %d" % wave

func _on_count_changed(alive: int) -> void:
	hud_count.text = "Enemies  %d" % alive

func _on_shield_changed(charges: int) -> void:
	hud_shield.text = "Shield  %d" % charges

func _on_coins_changed(total: int) -> void:
	hud_coins.text = "Coins  %d" % total

func _on_enemy_defeated(kind: int, shielded: bool) -> void:
	if not running:
		return
	defeats += 1
	var reward := 0
	match kind:
		ENEMY.Kind.MELEE:
			reward = tuning.shielded_coins if shielded else tuning.melee_coins
		ENEMY.Kind.RANGED:
			reward = tuning.ranged_coins
		ENEMY.Kind.BOMBER:
			reward = tuning.bomber_coins
	if reward <= 0:
		return
	if pending_coins == 0:
		_commit_coins.call_deferred()
	pending_coins += reward

func _commit_coins() -> void:
	if pending_coins > 0:
		coins_earned += Profile.award_coins(pending_coins)
		pending_coins = 0

func _on_status_changed(title: String, instruction: String) -> void:
	hud_status.text = title
	hud_instruction.text = instruction

func _on_last_enemy_hint_changed(hint: String) -> void:
	hud_enemy_hint.text = hint
	hud_enemy_hint.visible = not hint.is_empty()

func _on_opening_cleared() -> void:
	if not running or opening_time > 0.0:
		return
	opening_time = time_alive
	hud_opening_split.text = "Split  " + RunRecords.format_time(opening_time)
	hud_opening_split.show()
	if records_eligible:
		opening_best = RunRecords.record_opening(run_hero, opening_time)

func _on_balance_closed() -> void:
	if running:
		records_eligible = records_eligible and Balance.matches_defaults(scrolling)
	_restore_result_focus()

func _on_player_died() -> void:
	if not running:
		return
	_finish_run()
	stats_summary.text = "Wave %d   /   Kills %d   /   Time %s   /   Coins +%d" % [current_wave, defeats, RunRecords.format_time(time_alive), coins_earned]
	if opening_time > 0.0:
		split_summary.text = "Stage opening  " + RunRecords.format_time(opening_time)
		split_summary.show()
	_update_records_summary()
	hud_status.hide()
	hud_instruction.hide()
	hud_enemy_hint.hide()
	results.show()
	_restore_result_focus.call_deferred()

func _update_records_summary() -> void:
	if not records_eligible:
		record_summary.text = "Practice run with edited balance settings"
		record_summary.show()
		return
	var bests := RunRecords.record_run(scrolling, run_hero, current_wave, time_alive)
	var labels := PackedStringArray()
	if bests.get("wave", false):
		labels.append("wave")
	if bests.get("survival", false):
		labels.append("survival")
	if opening_best:
		labels.append("opening split")
	if not labels.is_empty():
		record_summary.text = "New personal best   ·   " + "   ·   ".join(labels)
		record_summary.show()

func _restore_result_focus() -> void:
	if not running and retry.is_inside_tree():
		retry.grab_focus()

func _unhandled_input(event: InputEvent) -> void:
	if not running and event.is_action_pressed("restart"):
		get_viewport().set_input_as_handled()
		_restart()

func _restart() -> void:
	_finish_run()
	get_tree().reload_current_scene()

func _mode_select() -> void:
	_finish_run()
	get_tree().change_scene_to_file(MENU_SCENE)

func _shop() -> void:
	get_tree().change_scene_to_file(SHOP_SCENE)

func _quit_game() -> void:
	_finish_run()
	get_tree().quit()

func _finish_run() -> void:
	if not running:
		return
	running = false
	pause_menu.available = false
	pause_button.hide()
	wave_manager.stop()
	_commit_coins()
