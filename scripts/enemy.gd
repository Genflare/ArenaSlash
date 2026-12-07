extends CharacterBody2D
## Enemy. Three kinds:
##   MELEE  - walks toward the player and swings (telegraphed) when close.
##   RANGED - keeps its distance and fires projectiles (often placed up high).
##   BOMBER - sprints straight at the player (~2x melee speed); on contact it
##            freezes and lights a 0.5s fuse, then detonates (kills the player if
##            still in blast radius). Kill it before the fuse ends and it just
##            dies - no explosion.
## One clean hit kills it. A SHIELD blocks the first frontal light hit (breaks,
## enemy survives); a second hit - or any HEAVY hit - kills it.
##
## ANIMATION HOOKS: idle, walk, attack_windup, attack, shield_break, death,
##                  fuse, explode

signal defeated(kind: int, shielded: bool)
signal sighting_reported(position: Vector2, radius: float, observed_at: int)

enum Kind { MELEE, RANGED, BOMBER }
@export var kind: Kind = Kind.MELEE
@export var has_shield := false

const GRAVITY := 1400.0
const MAX_FALL := 1300.0

const MELEE_RANGE := 66.0
const SHIELDED_MELEE_RANGE := 58.0
const MELEE_WINDUP := 0.45
const MELEE_ACTIVE := 0.16
const MELEE_RECOVER := 0.50

const RANGED_DESIRED := 360.0
const RANGED_TOOCLOSE := 230.0
const FIRE_INTERVAL := 1.7
const FIRE_WINDUP := 0.40
const FIRE_RECOVER := 0.25
const PROJECTILE_SPEED := 340.0

const BOMBER_CONTACT := 40.0    # distance at which it commits and lights the fuse
const BOMBER_FUSE := 0.5        # seconds of frozen ticking before it blows
const BOMBER_RADIUS := 80.0     # blast kill radius (sprint out of it to survive)
const VISUAL_ROLES := [&"melee", &"ranged", &"bomber"]
const MELEE_AWARENESS := preload("res://data/awareness/melee.tres")
const SHIELDED_AWARENESS := preload("res://data/awareness/shielded_melee.tres")
const RANGED_AWARENESS := preload("res://data/awareness/marksman.tres")
const BOMBER_AWARENESS := preload("res://data/awareness/bomber.tres")

var ProjectileScene: PackedScene = preload("res://scenes/Projectile.tscn")

@onready var body: Polygon2D = $Body
@onready var shield_visual: Polygon2D = $ShieldVisual
@onready var melee_hitbox: Area2D = $MeleeHitbox
@onready var melee_shape: CollisionShape2D = $MeleeHitbox/CollisionShape2D
@onready var hurtbox: Area2D = $Hurtbox
@onready var muzzle: Node2D = $Muzzle
@onready var telegraph: Polygon2D = $Telegraph
@onready var anim: AnimationPlayer = $AnimationPlayer
@onready var visual: Node = get_node_or_null("Visual")
@onready var shield_fx: Node = get_node_or_null("ShieldFx")

var tuning: RunTuning = RunTuning.new()
var patrol_mode: int = EnemyAwareness.PatrolMode.GUARD
var patrol_route := PackedVector2Array()
var awareness := EnemyAwareness.new()
var player: Node2D
var is_dead := false
var facing := 1
var shield_up := false
var attacking := false
var atk_phase := 0
var atk_timer := 0.0
var melee_hit_player := false
var fire_cd := 0.0
var fusing := false
var fuse_timer := 0.0
var fuse_warning_played := false
var base_color: Color = Color.WHITE
var _may_debug := false

func _ready() -> void:
	add_to_group("enemy")
	collision_layer = Layers.ENEMY_BIT
	collision_mask = Layers.WORLD_BIT          # collide with world only

	hurtbox.add_to_group("enemy_hurtbox")
	hurtbox.collision_layer = Layers.ENEMY_HURTBOX_BIT
	hurtbox.collision_mask = 0
	hurtbox.monitoring = false
	hurtbox.monitorable = true

	melee_hitbox.collision_layer = Layers.ENEMY_HITBOX_BIT
	melee_hitbox.collision_mask = Layers.PLAYER_HURTBOX_BIT
	melee_hitbox.monitoring = false
	melee_shape.disabled = true

	match kind:
		Kind.MELEE:
			body.color = Color(0.86, 0.27, 0.27)
		Kind.RANGED:
			body.color = Color(0.66, 0.36, 0.86)
		Kind.BOMBER:
			body.color = Color(0.96, 0.55, 0.13)
	base_color = body.color
	if visual and visual.has_method(&"set_role"):
		visual.call(&"set_role", VISUAL_ROLES[kind])
	shield_up = has_shield
	shield_visual.visible = shield_up
	telegraph.visible = false
	fire_cd = FIRE_INTERVAL * 0.6
	var balance := get_node_or_null("/root/Balance")
	_may_debug = balance != null and balance.call(&"can_edit")
	add_child(awareness)
	awareness.configure(_awareness_profile(), global_position, patrol_mode, patrol_route, kind == Kind.RANGED, facing)
	awareness.sighting_reported.connect(_report_sighting)
	_find_player()

func _physics_process(delta: float) -> void:
	if is_dead:
		return
	if player == null or not is_instance_valid(player):
		_find_player()

	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL)

	var player_alive: bool = is_instance_valid(player) and not player.is_dead
	if player_alive:
		awareness.tick(delta, player, facing, _may_debug and tuning.awareness_debug)
		if awareness.direct_sight:
			_face_player()
		if kind == Kind.RANGED and not attacking:
			fire_cd = maxf(0.0, fire_cd - delta)
		if awareness.direct_sight or attacking or fusing:
			_step_combat(delta)
		else:
			_follow_awareness(delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 800.0 * delta)

	move_and_slide()
	_place_side_visuals()
	_animate()

func _find_player() -> void:
	player = get_tree().get_first_node_in_group("player") as Node2D

func _awareness_profile() -> EnemyAwarenessProfile:
	match kind:
		Kind.RANGED:
			return RANGED_AWARENESS
		Kind.BOMBER:
			return BOMBER_AWARENESS
	return SHIELDED_AWARENESS if has_shield else MELEE_AWARENESS

func hear_alert(position: Vector2, observed_at: int) -> void:
	if not is_dead:
		awareness.receive_report(position, observed_at)

func _report_sighting(position: Vector2, radius: float, observed_at: int) -> void:
	CombatAudio.play(&"spotter", global_position)
	sighting_reported.emit(position, radius, observed_at)

func _step_combat(delta: float) -> void:
	match kind:
		Kind.MELEE:
			_melee_ai(delta)
		Kind.RANGED:
			_ranged_ai(delta)
		Kind.BOMBER:
			_bomber_ai(delta)

func _follow_awareness(delta: float) -> void:
	_set_facing(awareness.desired_facing)
	var speed := tuning.melee_speed
	match kind:
		Kind.RANGED:
			speed = tuning.ranged_speed
		Kind.BOMBER:
			speed = tuning.bomber_speed
	var to_goal := awareness.move_goal.x - global_position.x
	var step_speed := minf(absf(to_goal) / delta, speed * awareness.movement_scale)
	velocity.x = signf(to_goal) * step_speed

func _face_player() -> void:
	if attacking or fusing:
		return
	var direction := 1 if awareness.known_position.x >= global_position.x else -1
	_set_facing(direction)

func _set_facing(direction: int) -> void:
	facing = direction
	body.scale.x = facing
	muzzle.position.x = facing * 16.0
	if visual and visual.has_method(&"set_facing"):
		visual.call(&"set_facing", facing)

# ----------------------------------------------------------------- melee AI ---

func _melee_ai(delta: float) -> void:
	if attacking:
		velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
		_melee_step(delta)
		return
	var dist := global_position.distance_to(player.global_position)
	var attack_range := SHIELDED_MELEE_RANGE if has_shield else MELEE_RANGE
	if dist <= attack_range and awareness.can_start_attack(player, facing):
		velocity.x = 0.0
		_start_melee()
	else:
		var to_target := awareness.known_position.x - global_position.x
		velocity.x = clampf(to_target / delta, -tuning.melee_speed, tuning.melee_speed)

func _start_melee() -> void:
	attacking = true
	atk_phase = 0
	atk_timer = MELEE_WINDUP
	melee_hit_player = false
	telegraph.visible = true
	play_anim(&"attack_windup", MELEE_WINDUP, true)
	CombatAudio.play(&"melee_windup", global_position)

func _melee_step(delta: float) -> void:
	atk_timer -= delta
	match atk_phase:
		0:
			if atk_timer <= 0.0:
				atk_phase = 1
				atk_timer = MELEE_ACTIVE
				telegraph.visible = false
				_set_melee_active(true)
				play_anim(&"attack", MELEE_ACTIVE + MELEE_RECOVER, true)
				CombatAudio.play(&"melee_swing", global_position)
		1:
			_melee_check()
			if atk_timer <= 0.0:
				atk_phase = 2
				atk_timer = MELEE_RECOVER
				_set_melee_active(false)
		2:
			if atk_timer <= 0.0:
				attacking = false

func _set_melee_active(on: bool) -> void:
	if on:
		melee_hitbox.position = Vector2(facing * MELEE_RANGE * 0.7, -2)
	melee_hitbox.set_deferred("monitoring", on)
	melee_shape.set_deferred("disabled", not on)

func _melee_check() -> void:
	if melee_hit_player:
		return
	for area in melee_hitbox.get_overlapping_areas():
		if area.is_in_group("player_hurtbox"):
			var p := area.get_parent()
			if p and p.has_method(&"receive_hit"):
				melee_hit_player = true
				p.receive_hit()
				return

# ---------------------------------------------------------------- ranged AI ---

func _ranged_ai(delta: float) -> void:
	if attacking:
		velocity.x = move_toward(velocity.x, 0.0, 900.0 * delta)
		_ranged_step(delta)
		return
	var dx := awareness.known_position.x - global_position.x
	var dist := absf(dx)
	if dist < RANGED_TOOCLOSE:
		velocity.x = -signf(dx) * tuning.ranged_speed
	elif dist > RANGED_DESIRED + 80.0:
		velocity.x = signf(dx) * tuning.ranged_speed * 0.6
	else:
		velocity.x = move_toward(velocity.x, 0.0, 700.0 * delta)
	var next_x := clampf(global_position.x + velocity.x * delta, awareness.lane_min, awareness.lane_max)
	velocity.x = (next_x - global_position.x) / delta
	if fire_cd <= 0.0 and awareness.clear_firing_line(player, muzzle.global_position, facing):
		_start_fire()

func _start_fire() -> void:
	attacking = true
	atk_phase = 0
	atk_timer = FIRE_WINDUP
	telegraph.visible = true
	play_anim(&"attack_windup", FIRE_WINDUP, true)
	CombatAudio.play(&"marksman_windup", global_position)

func _ranged_step(delta: float) -> void:
	atk_timer -= delta
	match atk_phase:
		0:
			if atk_timer <= 0.0:
				telegraph.visible = false
				if not awareness.clear_firing_line(player, muzzle.global_position, facing):
					attacking = false
					fire_cd = FIRE_INTERVAL
					return
				_fire()
				atk_phase = 1
				atk_timer = FIRE_RECOVER
				play_anim(&"attack", FIRE_RECOVER, true)
		1:
			if atk_timer <= 0.0:
				attacking = false
				fire_cd = FIRE_INTERVAL

func _fire() -> void:
	if player == null or not is_instance_valid(player):
		return
	var proj := ProjectileScene.instantiate()
	get_parent().add_child(proj)
	proj.global_position = muzzle.global_position
	CombatAudio.play(&"marksman_shot", muzzle.global_position)
	var dir := (player.global_position - muzzle.global_position).normalized()
	if proj.has_method("setup"):
		proj.setup(dir, PROJECTILE_SPEED)

# ---------------------------------------------------------------- bomber AI ---

func _bomber_ai(delta: float) -> void:
	if fusing:
		velocity.x = 0.0                       # frozen while the fuse burns
		fuse_timer -= delta
		# flash between body colour and warning yellow as it counts down
		var bright := fmod(fuse_timer, 0.14) < 0.07
		body.color = Color(1.0, 0.95, 0.4) if bright else base_color
		telegraph.modulate.a = 1.0 if bright else 0.55
		if fuse_timer <= 0.0:
			_explode()
		elif fuse_timer <= 0.17 and not fuse_warning_played:
			fuse_warning_played = true
			CombatAudio.play(&"bomber_warning", global_position)
		return
	var dist := global_position.distance_to(player.global_position)
	if dist <= BOMBER_CONTACT and awareness.can_start_attack(player, facing):
		velocity.x = 0.0
		_start_fuse()
	else:
		var to_target := awareness.known_position.x - global_position.x
		velocity.x = clampf(to_target / delta, -tuning.bomber_speed, tuning.bomber_speed)

func _start_fuse() -> void:
	fusing = true
	fuse_timer = BOMBER_FUSE
	velocity.x = 0.0
	telegraph.visible = true
	play_anim(&"fuse", BOMBER_FUSE, true)
	CombatAudio.play(&"bomber_fuse", global_position)

func _explode() -> void:
	if is_dead:
		return
	CombatAudio.play(&"bomber_blast", global_position)
	if is_instance_valid(player) and player.has_method(&"receive_hit"):
		if global_position.distance_to(player.global_position) <= BOMBER_RADIUS:
			player.receive_hit()
	die(&"explode")

# -------------------------------------------------------- damage & shields ---

func receive_hit(from_position: Vector2, heavy: bool) -> void:
	if is_dead:
		return
	if shield_up and not heavy and _shielded_from(from_position):
		_break_shield()
		return
	CombatAudio.play(&"enemy_hit", global_position)
	die()
	defeated.emit(kind, has_shield)

func _shielded_from(from_position: Vector2) -> bool:
	var side := 1 if from_position.x >= global_position.x else -1
	return side == facing   # shield faces the player; struck from the front

func _break_shield() -> void:
	shield_up = false
	shield_visual.visible = false
	CombatAudio.play(&"shield_break", global_position)
	if shield_fx and shield_fx.has_method(&"play_clip"):
		shield_fx.call(&"play_clip", &"shield_break", 0.0, true)

func die(clip: StringName = &"death") -> void:
	if is_dead:
		return
	is_dead = true
	awareness.hide()
	collision_layer = 0
	hurtbox.set_deferred("monitorable", false)
	_set_melee_active(false)
	telegraph.visible = false
	shield_visual.hide()
	if shield_fx and shield_fx.has_method(&"stop"):
		shield_fx.call(&"stop")
	play_anim(clip, 0.0, true)
	var duration := _clip_length(clip)
	if duration > 0.0:
		get_tree().create_timer(duration, false).timeout.connect(queue_free)
	else:
		var fade := create_tween()
		fade.tween_property(self, "modulate:a", 0.0, 0.18)
		fade.tween_callback(queue_free)

# ------------------------------------------------------------------ visuals ---

func _place_side_visuals() -> void:
	shield_visual.position.x = facing * 22.0
	telegraph.position.x = facing * 44.0
	telegraph.scale.x = facing

func _animate() -> void:
	if attacking or fusing:
		return
	if absf(velocity.x) > 8.0:
		play_anim(&"walk")
	else:
		play_anim(&"idle")

func play_anim(clip: StringName, duration: float = 0.0, restart: bool = false) -> void:
	if visual and visual.has_method(&"play_clip"):
		visual.call(&"play_clip", clip, duration, restart)
	elif anim and anim.has_animation(clip):
		if restart or anim.current_animation != clip:
			anim.play(clip)

func _clip_length(clip: StringName) -> float:
	if visual and visual.has_method(&"clip_length"):
		return visual.call(&"clip_length", clip)
	if anim and anim.has_animation(clip):
		return anim.get_animation(clip).length
	return 0.0
