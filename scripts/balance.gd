extends Node

const SETTINGS_FILE := "user://arena_slash_balance.cfg"
const STAGE_DEFAULTS := preload("res://data/balance/stage.tres")
const ARENA_DEFAULTS := preload("res://data/balance/arena.tres")

var stage: RunTuning
var arena: RunTuning

func _ready() -> void:
	stage = _defaults(true)
	arena = _defaults(false)
	if not can_edit():
		return
	var config := ConfigFile.new()
	if config.load(SETTINGS_FILE) == OK:
		_read_preset(config, "stage", stage)
		_read_preset(config, "arena", arena)

func for_mode(scrolling: bool) -> RunTuning:
	return stage if scrolling else arena

func can_edit() -> bool:
	return OS.has_feature("editor") or OS.has_feature("balance_tools")

func matches_defaults(scrolling: bool) -> bool:
	var tuning := for_mode(scrolling)
	var shipped := STAGE_DEFAULTS if scrolling else ARENA_DEFAULTS
	for property in tuning.setting_properties():
		var current: Variant = tuning.get(property.name)
		var baseline: Variant = shipped.get(property.name)
		if current is float and baseline is float:
			if not is_equal_approx(current, baseline):
				return false
		elif current != baseline:
			return false
	return true

func restore_defaults(scrolling: bool) -> Error:
	if not can_edit():
		return ERR_UNAUTHORIZED
	var target := for_mode(scrolling)
	var defaults := _defaults(scrolling)
	for property in target.setting_properties():
		target.set(property.name, defaults.get(property.name))
	return save_settings()

func save_settings() -> Error:
	if not can_edit():
		return ERR_UNAUTHORIZED
	var config := ConfigFile.new()
	for property in stage.setting_properties():
		config.set_value("stage", property.name, stage.get(property.name))
		config.set_value("arena", property.name, arena.get(property.name))
	return config.save(SETTINGS_FILE)

func _defaults(scrolling: bool) -> RunTuning:
	var preset := STAGE_DEFAULTS if scrolling else ARENA_DEFAULTS
	return preset.duplicate() as RunTuning

func _read_preset(config: ConfigFile, section: String, preset: RunTuning) -> void:
	for property in preset.setting_properties():
		var current: Variant = preset.get(property.name)
		var value: Variant = config.get_value(section, property.name, current)
		if current is bool:
			if value is bool:
				preset.set(property.name, value)
		elif value is int or value is float:
			var bounds := String(property.hint_string).split(",")
			var checked := clampf(float(value), float(bounds[0]), float(bounds[1]))
			if current is int:
				preset.set(property.name, roundi(checked))
			else:
				preset.set(property.name, checked)
