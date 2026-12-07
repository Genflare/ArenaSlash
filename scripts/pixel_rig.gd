extends Sprite2D
## Playback for fixed-cell character and effect sheets. Combat owns all hit timing.

const HERO_ATLAS_SIZE := Vector2i(512, 512)
const SHEETS := {
	&"player": [preload("res://assets/sprites/samurai.png"), Vector2i(64, 64), Vector2(32, 56)],
	&"onmyoji": [preload("res://assets/sprites/onmyoji.png"), Vector2i(64, 64), Vector2(32, 56)],
	&"melee": [preload("res://assets/sprites/melee.png"), Vector2i(64, 64), Vector2(32, 56)],
	&"ranged": [preload("res://assets/sprites/ranged.png"), Vector2i(64, 64), Vector2(32, 56)],
	&"bomber": [preload("res://assets/sprites/bomber.png"), Vector2i(64, 64), Vector2(32, 56)],
	&"blast": [preload("res://assets/sprites/blast.png"), Vector2i(160, 96), Vector2(80, 60)],
	&"slash": [preload("res://assets/sprites/slash.png"), Vector2i(160, 96), Vector2(20, 48)],
	&"shield": [preload("res://assets/sprites/shield.png"), Vector2i(64, 64), Vector2(32, 32)],
	&"projectile": [preload("res://assets/sprites/projectile.png"), Vector2i(32, 24), Vector2(16, 12)],
}

# First cell, total cells, default seconds, loop.
const PLAYER_CLIPS := {
	&"idle": [0, 6, 0.72, true],
	&"run": [6, 8, 0.48, true],
	&"jump": [14, 3, 0.18, false],
	&"fall": [17, 3, 0.24, false],
	&"light_0": [20, 8, 0.26, false],
	&"light_1": [28, 8, 0.26, false],
	&"light_2": [36, 8, 0.26, false],
	&"heavy_windup": [44, 4, 0.20, false],
	&"heavy": [48, 7, 0.52, false],
	&"death": [55, 7, 0.45, false],
}
const ONMYOJI_CLIPS := {
	&"idle": [0, 6, 0.72, true],
	&"run": [6, 8, 0.56, true],
	&"jump": [14, 3, 0.18, false],
	&"fall": [17, 3, 0.24, false],
	&"light_0": [20, 8, 0.36, false],
	&"cast": [20, 8, 0.36, false],
	&"levitate": [28, 8, 0.50, true],
	&"death": [36, 7, 0.45, false],
}
const NINJA_CLIPS := {
	&"idle": [0, 6, 0.78, true],
	&"walk": [6, 8, 0.59, true],
	&"attack_windup": [14, 5, 0.45, false],
	&"attack": [19, 6, 0.66, false],
	&"death": [25, 7, 0.36, false],
	&"fuse": [32, 6, 0.50, false],
}
const SLASH_CLIPS := {
	&"light_0": [0, 7, 0.16, false],
	&"light_1": [7, 7, 0.16, false],
	&"light_2": [14, 7, 0.16, false],
	&"heavy": [21, 7, 0.18, false],
}
const SHIELD_CLIPS := {
	&"shield_pickup": [0, 6, 0.32, false],
	&"shield_absorb": [6, 6, 0.23, false],
	&"shield_break": [12, 6, 0.30, false],
}
const PROJECTILE_CLIPS := {
	&"idle": [0, 4, 0.13, true],
	&"deflect": [4, 5, 0.16, false],
}

@export var role: StringName = &"player"
@export var feet_offset := Vector2.ZERO
@export var hide_after_clip := false

var _current: StringName
var _sheet: StringName
var _sheet_override: Texture2D
var _elapsed := 0.0
var _duration := 0.0
var _first_cell := 0
var _cell_count := 0
var _loop := false
var _anticipation_cells := 0
var _anticipation_duration := 0.0

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	set_role(role)

func set_role(value: StringName) -> void:
	assert(SHEETS.has(value), "Unknown pixel rig role")
	if role != value:
		_sheet_override = null
	role = value
	_use_sheet(value)
	_current = &""
	if hide_after_clip:
		stop()
	else:
		play_clip(&"idle", 0.0, true)

func set_sheet_override(value: Texture2D) -> bool:
	if role != &"player" and role != &"onmyoji":
		return false
	if value != null and Vector2i(value.get_size()) != HERO_ATLAS_SIZE:
		return false
	_sheet_override = value
	if _sheet == role:
		texture = value if value != null else SHEETS[role][0]
	return true

func set_facing(direction: int) -> void:
	flip_h = direction < 0

func clip_length(clip: StringName) -> float:
	var data := _clip(clip)
	return float(data[2]) if not data.is_empty() else 0.0

func play_clip(clip: StringName, duration: float = 0.0, restart: bool = false, anticipation: int = 0) -> void:
	if clip == _current and not restart:
		return
	var data := _clip(clip)
	if data.is_empty():
		return
	_use_sheet(&"blast" if clip == &"explode" else role)
	_current = clip
	_first_cell = data[0]
	_cell_count = data[1]
	_duration = duration if duration > 0.0 else float(data[2])
	_loop = data[3]
	_elapsed = 0.0
	_anticipation_cells = 0
	_anticipation_duration = 0.0
	if role == &"player" and String(clip).begins_with("light_"):
		# The first two sheet cells are optional poses. The slash rig starts at impact.
		_anticipation_cells = clampi(anticipation, 0, 2)
		_anticipation_duration = minf(_anticipation_cells / 60.0, _duration * 0.20)
		_first_cell += 2 - _anticipation_cells
		_cell_count -= 2 - _anticipation_cells
	frame = _first_cell
	show()
	set_process(true)

func stop() -> void:
	_current = &""
	set_process(false)
	if hide_after_clip:
		hide()

func _process(delta: float) -> void:
	if not _loop and _elapsed >= _duration:
		frame = _first_cell + _cell_count - 1
		set_process(false)
		if hide_after_clip:
			hide()
		return
	var playback_time := fmod(_elapsed, _duration) if _loop else _elapsed
	var cell := 0
	if playback_time < _anticipation_duration:
		cell = floori(playback_time / _anticipation_duration * _anticipation_cells)
	else:
		var progress := (playback_time - _anticipation_duration) / (_duration - _anticipation_duration)
		cell = _anticipation_cells + floori(progress * (_cell_count - _anticipation_cells))
	frame = _first_cell + mini(cell, _cell_count - 1)
	_elapsed += delta

func _use_sheet(sheet: StringName) -> void:
	if _sheet == sheet:
		return
	_sheet = sheet
	var data: Array = SHEETS[sheet]
	var cell_size: Vector2i = data[1]
	var anchor: Vector2 = data[2]
	frame = 0
	hframes = 1
	vframes = 1
	texture = _sheet_override if sheet == role and _sheet_override != null else data[0]
	hframes = roundi(texture.get_width() / float(cell_size.x))
	vframes = roundi(texture.get_height() / float(cell_size.y))
	offset = Vector2(cell_size) * 0.5 - anchor + feet_offset
	if sheet == &"blast":
		offset.y -= 12.0

func _clip(clip: StringName) -> Array:
	match role:
		&"player": return PLAYER_CLIPS.get(clip, [])
		&"onmyoji": return ONMYOJI_CLIPS.get(clip, [])
		&"slash": return SLASH_CLIPS.get(clip, [])
		&"shield": return SHIELD_CLIPS.get(clip, [])
		&"projectile": return PROJECTILE_CLIPS.get(clip, [])
		&"bomber":
			if clip == &"explode":
				return [0, 8, 0.40, false]
			return NINJA_CLIPS.get(clip, [])
		&"ranged":
			if clip == &"attack":
				return [19, 6, 0.25, false]
			if clip == &"attack_windup":
				return [14, 5, 0.40, false]
	if clip == &"fuse":
		return []
	return NINJA_CLIPS.get(clip, [])
