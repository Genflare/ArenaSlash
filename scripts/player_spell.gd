extends Node2D
## One immediate strike followed by a short impact effect.

const IMPACT_FADE := 0.22
const AURA := Color("#be81ff")
const FLARE := Color("#eaddff")

var radius: float
var elapsed := 0.0
var blocked := false

func _ready() -> void:
	z_index = 3
	add_to_group(&"player_spell")

func _physics_process(delta: float) -> void:
	elapsed += delta
	if elapsed >= IMPACT_FADE:
		queue_free()
	queue_redraw()

func detonate(origin: Vector2, blast_radius: float) -> void:
	radius = blast_radius
	var physics := get_world_2d().direct_space_state
	if _blocked(physics, origin, global_position):
		blocked = true
		CombatAudio.play(&"spell_blocked", origin)
		return
	CombatAudio.play(&"spell_burst", global_position)
	var circle := CircleShape2D.new()
	circle.radius = radius
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = circle
	query.transform = Transform2D(0.0, global_position)
	query.collision_mask = Layers.ENEMY_HURTBOX_BIT | Layers.ENEMY_HITBOX_BIT
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var damaged: Dictionary = {}
	for result in physics.intersect_shape(query, 256):
		var area := result["collider"] as Area2D
		if _blocked(physics, global_position, area.global_position):
			continue
		if area.is_in_group(&"enemy_hurtbox"):
			var enemy := area.get_parent()
			var id := enemy.get_instance_id()
			if not damaged.has(id):
				damaged[id] = true
				enemy.receive_hit(origin, true)
		elif area.is_in_group(&"projectile"):
			area.deflect(true)

func _blocked(physics: PhysicsDirectSpaceState2D, from: Vector2, to: Vector2) -> bool:
	if from.is_equal_approx(to):
		return false
	var ray := PhysicsRayQueryParameters2D.create(from, to, Layers.WORLD_BIT)
	ray.hit_from_inside = true
	return not physics.intersect_ray(ray).is_empty()

func _draw() -> void:
	_draw_impact(clampf(elapsed / IMPACT_FADE, 0.0, 1.0))

func _draw_impact(progress: float) -> void:
	if blocked:
		draw_arc(Vector2.ZERO, radius * (1.0 - progress), 0.0, TAU, 36, Color(AURA, 1.0 - progress), 2.0)
		return
	draw_circle(Vector2.ZERO, radius, Color(AURA, (1.0 - progress) * 0.42))
	draw_arc(Vector2.ZERO, radius * lerpf(0.65, 1.08, progress), 0.0, TAU, 48, Color(FLARE, 1.0 - progress), 4.0)
	for index in range(8):
		var direction := Vector2.from_angle(index * TAU / 8.0 + PI / 8.0)
		var spark_at := direction * radius * lerpf(0.3, 1.14, progress)
		draw_line(spark_at, spark_at + direction * (1.0 - progress) * radius * 0.34, Color(FLARE, 1.0 - progress), 3.0)
