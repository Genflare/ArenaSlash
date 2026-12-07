extends Node

const FILE_PATH := "user://arena_slash_records.cfg"
const PENDING_PATH := "user://arena_slash_records.pending"
const EMPTY := {"wave": 0, "survival_cs": 0, "opening_cs": 0}

var _records: Dictionary = {}


func _ready() -> void:
	var saved := ConfigFile.new()
	if saved.load(FILE_PATH) != OK:
		return
	for hero: StringName in Profile.HEROES:
		for scrolling: bool in [true, false]:
			var section := _section(scrolling, hero)
			if not saved.has_section(section):
				continue
			var record := EMPTY.duplicate()
			for key: String in EMPTY:
				var value: Variant = saved.get_value(section, key, 0)
				if value is int and value >= 0:
					record[key] = value
			_records[section] = record


func record_opening(hero: StringName, time: float) -> bool:
	var elapsed := _centiseconds(time)
	if elapsed == 0 or not Profile.HEROES.has(hero):
		return false
	var section := _section(true, hero)
	var record := _snapshot(section)
	if record.opening_cs > 0 and elapsed >= record.opening_cs:
		return false
	record.opening_cs = elapsed
	return _save(section, record)


func record_run(scrolling: bool, hero: StringName, wave: int, time: float) -> Dictionary:
	var flags := {"wave": false, "survival": false}
	var elapsed := _centiseconds(time)
	if elapsed == 0 or wave < 1 or not Profile.HEROES.has(hero):
		return flags
	var section := _section(scrolling, hero)
	var record := _snapshot(section)
	var wave_best: bool = wave > record.wave
	var survival_best: bool = elapsed > record.survival_cs
	if not wave_best and not survival_best:
		return flags
	record.wave = maxi(wave, record.wave)
	record.survival_cs = maxi(elapsed, record.survival_cs)
	if _save(section, record):
		flags.wave = wave_best
		flags.survival = survival_best
	return flags


func get_record(scrolling: bool, hero: StringName) -> Dictionary:
	var record := _snapshot(_section(scrolling, hero))
	return {"wave": record.wave, "survival": record.survival_cs / 100.0, "opening": record.opening_cs / 100.0}


func format_time(time: float) -> String:
	var elapsed := _centiseconds(time)
	@warning_ignore("integer_division")
	var minutes := elapsed / 6000
	@warning_ignore("integer_division")
	var seconds := elapsed / 100 % 60
	return "%02d:%02d.%02d" % [minutes, seconds, elapsed % 100]


func _centiseconds(time: float) -> int:
	if not is_finite(time) or time <= 0.0:
		return 0
	# The small offset avoids displaying the previous tick at a floating-point boundary.
	return floori(minf(time, 90_000_000_000_000.0) * 100.0 + 0.000001)


func _section(scrolling: bool, hero: StringName) -> String:
	return "%s_%s" % ["stage" if scrolling else "arena", hero]


func _snapshot(section: String) -> Dictionary:
	var record: Dictionary = _records.get(section, EMPTY)
	return record.duplicate()


func _save(section: String, record: Dictionary) -> bool:
	var candidate := _records.duplicate()
	candidate[section] = record
	var saved := ConfigFile.new()
	for key: String in candidate:
		for field: String in EMPTY:
			saved.set_value(key, field, candidate[key][field])
	var error := saved.save(PENDING_PATH)
	if error == OK:
		error = DirAccess.rename_absolute(
			ProjectSettings.globalize_path(PENDING_PATH),
			ProjectSettings.globalize_path(FILE_PATH)
		)
	if error != OK:
		push_warning("Could not save Arena Slash records: %s" % error_string(error))
		return false
	_records = candidate
	return true
