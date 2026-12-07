extends Area2D

var tuning: RunTuning = RunTuning.new()
var bob := 0.0

@onready var art: Node2D = $Art

func _ready() -> void:
	visible = tuning.shield_pickups_enabled

func _physics_process(delta: float) -> void:
	visible = tuning.shield_pickups_enabled
	if not visible:
		return

	bob = fposmod(bob + 3.0 * delta, TAU)
	art.position.y = roundf(sin(bob) * 3.0)
	for player in get_overlapping_bodies():
		if player.is_in_group("player") and player.collect_shield():
			hide()
			queue_free()
			return
