class_name RunTuning
extends Resource

@export_group("Enemies")
@export_range(30.0, 650.0, 5.0) var melee_speed := 115.0
@export_range(20.0, 550.0, 5.0) var ranged_speed := 70.0
@export_range(40.0, 750.0, 5.0) var bomber_speed := 230.0
@export_range(0, 60, 1) var melee_count := 3
@export_range(0, 60, 1) var ranged_count := 1
@export_range(0, 60, 1) var bomber_count := 1
@export_range(0.0, 8.0, 0.1) var melee_growth := 1.0
@export_range(0.0, 8.0, 0.1) var ranged_growth := 0.5
@export_range(0.0, 8.0, 0.01) var bomber_growth := 1.0 / 3.0
@export_range(0.0, 1.0, 0.05) var shielded_enemy_chance := 0.4

@export_group("Awareness")
@export_range(0, 100, 1) var high_alert_percent := 25
@export var awareness_debug := false

@export_group("Waves")
@export_range(0.0, 4.0, 0.01) var spawn_interval := 0.0
@export_range(0.0, 12.0, 0.1) var wave_rest := 2.5
@export_range(0, 100, 1) var living_cap := 0
@export_range(1, 4, 1) var opening_groups := 1

@export_group("Samurai")
@export_range(80.0, 500.0, 5.0) var samurai_speed := 235.0
@export_range(80.0, 650.0, 5.0) var samurai_sprint_speed := 290.0
@export_range(0.5, 3.0, 0.05) var attack_speed := 1.0
@export_range(0.5, 3.0, 0.05) var anticipation_speed_threshold := 1.4

@export_group("Onmyoji")
@export_range(80.0, 500.0, 5.0) var onmyoji_speed := 165.0
@export_range(80.0, 650.0, 5.0) var onmyoji_sprint_speed := 205.0
@export_range(90.0, 650.0, 5.0) var spell_distance := 285.0
@export_range(15.0, 120.0, 1.0) var spell_radius := 58.0
@export_range(0.10, 3.0, 0.05) var spell_cooldown := 0.60
@export_range(15.0, 250.0, 1.0) var levitate_fall_speed := 72.0
@export_range(0.1, 4.0, 0.05) var levitate_duration := 1.25
@export_range(30.0, 360.0, 5.0) var blink_distance := 160.0
@export_range(0.25, 8.0, 0.05) var blink_cooldown := 2.0

@export_group("Player shield")
@export var shield_pickups_enabled := false
@export_range(1, 12, 1) var shield_durability := 1
@export_range(0.0, 0.5, 0.01) var shield_grace := 0.15

@export_group("Coin rewards")
@export_range(0, 999, 1) var melee_coins := 2
@export_range(0, 999, 1) var shielded_coins := 4
@export_range(0, 999, 1) var ranged_coins := 3
@export_range(0, 999, 1) var bomber_coins := 5

func setting_properties() -> Array[Dictionary]:
	var settings: Array[Dictionary] = []
	for property in get_property_list():
		var is_script_setting: bool = (property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0
		var is_exported: bool = (property.usage & PROPERTY_USAGE_EDITOR) != 0
		if is_script_setting and is_exported:
			settings.append(property)
	return settings
