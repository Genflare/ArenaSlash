extends Node
## Short, local combat cues with reserved voices for warnings and player feedback.

const SETTINGS_PATH := "user://arena_slash_audio.cfg"
const COMBAT_VOICES := 9
const PRIORITY_VOICES := 5
const MIX_HEADROOM_DB := -6.0
const DEFAULT_THROTTLE_MS := 46
const AUDIBLE_DISTANCE := 1000.0

const CUE_FOLDER := "res://assets/audio/combat/"
const PRIORITY_CUES := [
	&"player_death", &"shield_pickup", &"shield_absorb", &"shield_break",
	&"bomber_fuse", &"bomber_warning", &"bomber_blast",
]
const THROTTLE_MS := {
	&"spotter": 170,
	&"enemy_hit": 72,
	&"deflect": 90,
	&"bomber_fuse": 105,
	&"bomber_warning": 85,
}

var volume_percent := 85.0
var _voices: Array[AudioStreamPlayer2D] = []
var _priority_voices: Array[AudioStreamPlayer2D] = []
var _last_cue_ms: Dictionary[StringName, int] = {}
var _streams: Dictionary[StringName, AudioStream] = {}
var _ui: AudioStreamPlayer

func _ready() -> void:
	var settings := ConfigFile.new()
	if settings.load(SETTINGS_PATH) == OK:
		var saved: Variant = settings.get_value("audio", "combat_volume", volume_percent)
		if saved is float or saved is int:
			var value := float(saved)
			if is_finite(value):
				volume_percent = clampf(value, 0.0, 100.0)
	_voices = _make_voices(COMBAT_VOICES)
	_priority_voices = _make_voices(PRIORITY_VOICES)
	_ui = AudioStreamPlayer.new()
	_ui.volume_db = _volume_db()
	add_child(_ui)
	get_tree().scene_changed.connect(_clear_voices)

func play(cue: StringName, position: Vector2) -> void:
	if volume_percent <= 0.0 or get_tree().paused:
		return
	var camera := get_viewport().get_camera_2d()
	if camera != null and position.distance_squared_to(camera.get_screen_center_position()) >= AUDIBLE_DISTANCE * AUDIBLE_DISTANCE:
		return
	var now := Time.get_ticks_msec()
	var interval: int = THROTTLE_MS.get(cue, DEFAULT_THROTTLE_MS)
	if now - _last_cue_ms.get(cue, -interval) < interval:
		return
	var priority := cue in PRIORITY_CUES
	var voice := _first_available(_priority_voices if priority else _voices)
	if voice == null and priority:
		voice = _first_available(_voices)
	if voice == null and cue == &"player_death":
		voice = _priority_voices[0]
		voice.stop()
	if voice == null:
		return
	var stream := _stream_for(cue)
	if stream == null:
		return
	_last_cue_ms[cue] = now
	voice.global_position = position
	voice.stream = stream
	voice.play()

func play_ui(cue: StringName) -> void:
	if volume_percent <= 0.0 or _ui == null:
		return
	var stream := _stream_for(cue)
	if stream == null:
		return
	_ui.stream = stream
	_ui.play()

func set_volume(percent: float) -> void:
	if not is_finite(percent):
		return
	volume_percent = clampf(percent, 0.0, 100.0)
	for voice in _voices + _priority_voices:
		voice.volume_db = _volume_db()
	if _ui != null:
		_ui.volume_db = _volume_db()
	if volume_percent == 0.0:
		_clear_voices()

func save_settings() -> Error:
	var settings := ConfigFile.new()
	settings.set_value("audio", "combat_volume", volume_percent)
	return settings.save(SETTINGS_PATH)

func _stream_for(cue: StringName) -> AudioStream:
	if _streams.has(cue):
		return _streams[cue]
	var path := CUE_FOLDER.path_join("%s.wav" % cue)
	if ResourceLoader.exists(path, "AudioStream"):
		var stream := load(path) as AudioStream
		if stream != null:
			_streams[cue] = stream
			return stream
	return null

func _make_voices(count: int) -> Array[AudioStreamPlayer2D]:
	var voices: Array[AudioStreamPlayer2D] = []
	for _index in range(count):
		var voice := AudioStreamPlayer2D.new()
		voice.volume_db = _volume_db()
		voice.max_distance = AUDIBLE_DISTANCE
		voice.panning_strength = 0.65
		add_child(voice)
		voices.append(voice)
	return voices

func _first_available(voices: Array[AudioStreamPlayer2D]) -> AudioStreamPlayer2D:
	for voice in voices:
		if not voice.playing:
			return voice
	return null

func _volume_db() -> float:
	return linear_to_db(maxf(0.001, volume_percent / 100.0)) + MIX_HEADROOM_DB

func _clear_voices() -> void:
	for voice in _voices + _priority_voices:
		voice.stop()
	if _ui != null:
		_ui.stop()
	_last_cue_ms.clear()
