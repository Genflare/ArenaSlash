extends Node2D

const PLAYER_SCENE := preload("res://scenes/Player.tscn")
const TARGET_SCENE := preload("res://scenes/TutorialTarget.tscn")
const PAUSE_MENU := preload("res://scripts/pause_menu.gd")
const MAIN_MENU := "res://scenes/Menu.tscn"

@export var lesson_sets: Array[TutorialLessonSet] = []
@export var practice_tuning: RunTuning
@export var camera_bounds := Rect2i(0, 0, 1280, 720)
@onready var spawn: Marker2D = $PlayerSpawn
@onready var hud: Control = $HUD/Root

var _lesson_set: TutorialLessonSet
var _lesson: TutorialLesson
var _player
var _target: Node2D
var _lesson_index := -1
var _elapsed := 0.0
var _combo_hits := 0
var _changing_lesson := false
var _progress: Label
var _title: Label
var _instructions: Label
var _skip: Button
var _menu: Button

func _ready() -> void:
	for candidate in lesson_sets:
		if candidate != null and candidate.hero == Profile.selected_hero:
			_lesson_set = candidate
			break
	_build_hud()
	if _lesson_set == null or _lesson_set.lessons.is_empty():
		_progress.text = "TUTORIAL"
		_title.text = "Choose a hero to practice"
		_instructions.text = "This hero does not have a lesson set. Return to the menu to choose another hero."
		_skip.hide()
		_menu.grab_focus()
		return
	_advance_lesson()

func _physics_process(delta: float) -> void:
	if _lesson == null or _changing_lesson:
		return
	var displacement: Vector2 = _player.global_position - spawn.global_position
	match _lesson.check:
		TutorialLesson.Check.WALK:
			if absf(displacement.x) >= _lesson.amount:
				_request_advance()
		TutorialLesson.Check.JUMP:
			if displacement.y <= -_lesson.amount:
				_request_advance()
		TutorialLesson.Check.SPRINT:
			var threshold: float = _player.tuning.samurai_speed
			if _player.hero_id == Profile.ONMYOJI:
				threshold = _player.tuning.onmyoji_speed
			if Input.is_action_pressed("sprint") and absf(_player.velocity.x) > threshold:
				_track_duration(delta)
		TutorialLesson.Check.LEVITATE:
			if _player.levitating:
				_track_duration(delta)
		TutorialLesson.Check.BLINK:
			if _player.blink_trail_remaining > 0.0 and _player.blink_end.distance_to(_player.blink_start) >= _lesson.amount:
				_request_advance()

func _track_duration(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _lesson.amount:
		_request_advance()

func _build_hud() -> void:
	hud.theme = GameStyle.make_theme()
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", GameStyle.box(Color("#101c26f4"), GameStyle.BORDER, 20))
	hud.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	panel.offset_left = 30
	panel.offset_right = -30
	panel.offset_top = 24
	panel.offset_bottom = 176

	var layout := VBoxContainer.new()
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_theme_constant_override("separation", 8)
	panel.add_child(layout)

	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_constant_override("separation", 9)
	layout.add_child(header)
	_progress = GameStyle.label("", 16, GameStyle.TEAL)
	_progress.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_progress)
	_skip = GameStyle.button("Skip lesson", _request_advance)
	header.add_child(_skip)
	_menu = GameStyle.button("Back to menu", _return_to_menu)
	header.add_child(_menu)

	_title = GameStyle.label("", 29)
	layout.add_child(_title)
	_instructions = GameStyle.label("", 18, GameStyle.MUTED)
	_instructions.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(_instructions)

	var pause = PAUSE_MENU.new()
	hud.add_child(pause)
	pause.configure(_restart, _return_to_menu)
	header.add_child(GameStyle.button("Pause  Esc", pause.open))

func _request_advance() -> void:
	if _changing_lesson:
		return
	_changing_lesson = true
	_advance_lesson.call_deferred()

func _advance_lesson() -> void:
	_lesson_index += 1
	_elapsed = 0.0
	_combo_hits = 0
	if is_instance_valid(_target):
		_target.queue_free()
		_target = null
	if _lesson_index >= _lesson_set.lessons.size():
		_finish_tutorial()
		return
	_lesson = _lesson_set.lessons[_lesson_index]
	if _lesson == null:
		_advance_lesson.call_deferred()
		return
	_progress.text = "%s tutorial  /  Lesson %d of %d" % [_lesson_set.hero_name, _lesson_index + 1, _lesson_set.lessons.size()]
	_title.text = _lesson.title
	_instructions.text = _lesson.instructions
	_spawn_player()
	match _lesson.check:
		TutorialLesson.Check.LIGHT_CHAIN, TutorialLesson.Check.HEAVY_HIT, TutorialLesson.Check.SPELL_HIT:
			_spawn_target()
	_changing_lesson = false

func _spawn_player() -> void:
	if is_instance_valid(_player):
		_player.queue_free()
	_player = PLAYER_SCENE.instantiate()
	_player.hero_id = Profile.selected_hero
	_player.cosmetic_texture = Profile.equipped_sheet(_player.hero_id)
	_player.tuning = practice_tuning.duplicate() if practice_tuning != null else RunTuning.new()
	_player.position = to_local(spawn.global_position)
	add_child(_player)
	var camera: Camera2D = _player.get_node("Camera2D")
	camera.limit_left = camera_bounds.position.x
	camera.limit_top = camera_bounds.position.y
	camera.limit_right = camera_bounds.end.x
	camera.limit_bottom = camera_bounds.end.y
	camera.position_smoothing_enabled = false
	camera.reset_smoothing()

func _spawn_target() -> void:
	var target = TARGET_SCENE.instantiate()
	target.shielded = _lesson.check == TutorialLesson.Check.HEAVY_HIT
	target.position = to_local(spawn.global_position) + _lesson.target_offset
	target.struck.connect(_on_target_struck)
	add_child(target)
	_target = target

func _on_target_struck(heavy: bool) -> void:
	if _changing_lesson or _lesson == null:
		return
	match _lesson.check:
		TutorialLesson.Check.LIGHT_CHAIN:
			if not heavy:
				var step := int(_player.combo_step)
				if _combo_hits == step:
					_combo_hits += 1
				else:
					_combo_hits = 1 if step == 0 else 0
				if _combo_hits >= 3:
					_request_advance()
		TutorialLesson.Check.HEAVY_HIT, TutorialLesson.Check.SPELL_HIT:
			if heavy:
				_request_advance()

func _finish_tutorial() -> void:
	_lesson = null
	if is_instance_valid(_player):
		_player.set_physics_process(false)
	_progress.text = "%s tutorial  /  Complete" % _lesson_set.hero_name
	_title.text = "Practice complete"
	_instructions.text = "Return to the menu when you’re ready to enter the Stage or Arena."
	_skip.hide()
	_menu.grab_focus()

func _restart() -> void:
	get_tree().reload_current_scene()

func _return_to_menu() -> void:
	get_tree().change_scene_to_file(MAIN_MENU)

func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("#151e2e"))
	for index in range(0, 1280, 160):
		draw_rect(Rect2(index + 7, 211, 146, 308), Color("#1e2c3a"))
		draw_rect(Rect2(index + 12, 226, 136, 138), Color("#263945"))
		draw_rect(Rect2(index + 16, 230, 128, 130), Color("#324652"))
		for bar in range(38, 140, 26):
			draw_rect(Rect2(index + bar, 230, 2, 130), Color("#253746"))
		for bar in [262, 297, 329]:
			draw_rect(Rect2(index + 16, bar, 128, 2), Color("#253746"))
		draw_rect(Rect2(index + 7, 516, 146, 4), Color("#7a5b57"))
	draw_rect(Rect2(0, 520, 1280, 33), Color("#413645"))
	draw_rect(Rect2(0, 520, 1280, 3), Color("#ad8066"))
	draw_rect(Rect2(0, 554, 1280, 166), Color("#0d171f"))
	for tile in range(0, 1280, 80):
		draw_rect(Rect2(tile, 523, 2, 30), Color("#302e3c"))
		draw_rect(Rect2(tile + 6, 538, 46, 1), Color("#5e484f"))
	draw_rect(Rect2(210, 511, 650, 7), Color("#36575c"))
	draw_rect(Rect2(210, 513, 650, 1), Color("#72a89c"))
