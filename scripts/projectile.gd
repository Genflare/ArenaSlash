extends Area2D
## Enemy projectile. Kills the player on contact, dies on walls, and can be
## destroyed (deflected) by the player's slash.

const LIFETIME := 5.0

@onready var visual: Node = get_node_or_null("Visual")

var velocity := Vector2.ZERO
var life := 0.0
var dead := false
var pending_player: Node

func _ready() -> void:
	add_to_group("projectile")
	collision_layer = Layers.ENEMY_HITBOX_BIT
	collision_mask = Layers.WORLD_BIT | Layers.PLAYER_HURTBOX_BIT
	monitoring = true
	monitorable = true
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	if visual and visual.has_method(&"play_clip"):
		visual.call(&"set_role", &"projectile")
		visual.call(&"play_clip", &"idle")

func setup(dir: Vector2, speed: float) -> void:
	velocity = dir.normalized() * speed
	rotation = velocity.angle()

func _physics_process(delta: float) -> void:
	if dead or is_queued_for_deletion():
		return
	if is_instance_valid(pending_player):
		pending_player.receive_hit()
		deflect()
		return
	global_position += velocity * delta
	life += delta
	if life > LIFETIME:
		queue_free()

func _on_body_entered(_b: Node) -> void:
	deflect()   # hit world/wall

func _on_area_entered(a: Area2D) -> void:
	if not dead and a.is_in_group("player_hurtbox"):
		# Our later physics callback lets an overlapping slash resolve before impact.
		pending_player = a.get_parent()

func deflect(from_player: bool = false) -> void:
	if dead:
		return
	dead = true
	if from_player:
		CombatAudio.play(&"deflect", global_position)
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	if visual and visual.has_method(&"clip_length"):
		var duration: float = visual.call(&"clip_length", &"deflect")
		if duration > 0.0:
			visual.call(&"play_clip", &"deflect", duration, true)
			get_tree().create_timer(duration, false).timeout.connect(queue_free)
			return
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 0.0, 0.08)
	fade.tween_callback(queue_free)
