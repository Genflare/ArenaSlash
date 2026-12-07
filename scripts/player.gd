extends CharacterBody2D

signal died
signal shield_changed(charges: int)

const SPELL = preload("res://scripts/player_spell.gd")
const SAMURAI := &"samurai"
const ONMYOJI := &"onmyoji"
const CAST_POSE_DURATION := 0.36
const BLINK_MIN_DISTANCE := 8.0
const BLINK_TRAIL_DURATION := 0.16
const ACCEL := 2400.0
const AIR_ACCEL := 1600.0
const FRICTION := 2600.0
const JUMP_VELOCITY := -560.0
const GRAVITY := 1400.0
const MAX_FALL := 1300.0
const COYOTE_TIME := 0.10
const JUMP_BUFFER := 0.10

const COMBO_WINDOW := 0.40
const LIGHT_ACTIVE := 0.16
const LIGHT_RECOVER := 0.10
const HEAVY_WINDUP := 0.20
const HEAVY_ACTIVE := 0.18
const HEAVY_RECOVER := 0.34
const HEAVY_COOLDOWN := 0.80
const LIGHT_DIST := [46.0, 50.0, 62.0]
const LIGHT_SIZE := [Vector2(64, 40), Vector2(64, 44), Vector2(88, 56)]
const HEAVY_DIST := 70.0
const HEAVY_SIZE := Vector2(108, 74)

enum State { IDLE, LIGHT, HEAVY }
enum Phase { WINDUP, ACTIVE, RECOVERY }

@onready var body: Polygon2D = $Body
@onready var aim_pivot: Node2D = $AimPivot
@onready var hitbox: Area2D = $AimPivot/Hitbox
@onready var hitbox_shape: CollisionShape2D = $AimPivot/Hitbox/CollisionShape2D
@onready var slash_visual: Polygon2D = $AimPivot/Hitbox/SlashVisual
@onready var hurtbox: Area2D = $Hurtbox
@onready var visual: Node = get_node_or_null("Visual")
@onready var slash_fx: Node = get_node_or_null("AimPivot/SlashFx")
@onready var shield_fx: Node = get_node_or_null("ShieldFx")
@onready var animation: AnimationPlayer = $AnimationPlayer

var tuning: RunTuning = RunTuning.new()
var hero_id: StringName = SAMURAI
var cosmetic_texture: Texture2D
var state := State.IDLE
var phase := Phase.ACTIVE
var state_timer := 0.0
var attack_speed := 1.0
var combo_step := 0
var combo_timer := 0.0
var queued_light := false
var heavy_cd := 0.0
var coyote := 0.0
var jump_buffer := 0.0
var facing := 1
var swing_hits: Dictionary = {}
var slash_query := PhysicsShapeQueryParameters2D.new()
var is_dead := false
var shield_charges := 0
var shield_grace_remaining := 0.0
var spell_cooldown_remaining := 0.0
var blink_cooldown_remaining := 0.0
var blink_trail_remaining := 0.0
var blink_start := Vector2.ZERO
var blink_end := Vector2.ZERO
var cast_pose_remaining := 0.0
var levitate_remaining := 0.0
var levitating := false

func _ready() -> void:
	# Resolve slashes before enemy attacks and queued projectile impacts this tick.
	process_physics_priority = -10
	add_to_group("player")
	collision_layer = Layers.PLAYER_BIT
	collision_mask = Layers.WORLD_BIT
	hurtbox.add_to_group("player_hurtbox")
	hurtbox.collision_layer = Layers.PLAYER_HURTBOX_BIT
	hurtbox.collision_mask = 0
	hurtbox.monitoring = false
	hurtbox.monitorable = true

	hitbox.collision_layer = 0
	hitbox.collision_mask = 0
	hitbox.monitoring = false
	hitbox_shape.disabled = true
	slash_visual.hide()
	# Query the authored shape directly so the first active tick can connect at any attack speed.
	slash_query.shape = RectangleShape2D.new()
	slash_query.collision_mask = Layers.ENEMY_HURTBOX_BIT | Layers.ENEMY_HITBOX_BIT
	slash_query.collide_with_areas = true
	slash_query.collide_with_bodies = false
	if visual and visual.has_method(&"set_role"):
		visual.call(&"set_role", ONMYOJI if hero_id == ONMYOJI else &"player")
		if cosmetic_texture and visual.has_method(&"set_sheet_override"):
			visual.call(&"set_sheet_override", cosmetic_texture)

func _physics_process(delta: float) -> void:
	if is_dead:
		return
	_tick_timers(delta)
	_read_input()
	_move(delta)
	move_and_slide()
	_aim()
	_update_attack(delta)
	_animate()

func _read_input() -> void:
	if Input.is_action_just_pressed("jump"):
		jump_buffer = JUMP_BUFFER
	if hero_id == ONMYOJI:
		if Input.is_action_just_pressed("blink"):
			_try_blink()
		if Input.is_action_just_pressed("attack_light"):
			_try_spell()
		return
	if Input.is_action_just_pressed("attack_light"):
		_try_light()
	if Input.is_action_just_pressed("attack_heavy"):
		_try_heavy()

func _move(delta: float) -> void:
	var dir := Input.get_axis("move_left", "move_right")
	var grounded := is_on_floor()
	levitating = false
	if grounded:
		coyote = COYOTE_TIME
		levitate_remaining = tuning.levitate_duration
	else:
		velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL)
		coyote -= delta
		if hero_id == ONMYOJI and velocity.y > 0.0 and levitate_remaining > 0.0 and Input.is_action_pressed("attack_heavy"):
			velocity.y = minf(velocity.y, tuning.levitate_fall_speed)
			levitate_remaining = maxf(0.0, levitate_remaining - delta)
			levitating = true

	var accel := ACCEL if grounded else AIR_ACCEL
	var sprinting := Input.is_action_pressed("sprint")
	var top_speed := tuning.samurai_sprint_speed if sprinting else tuning.samurai_speed
	if hero_id == ONMYOJI:
		top_speed = tuning.onmyoji_sprint_speed if sprinting else tuning.onmyoji_speed
	if dir != 0.0:
		velocity.x = move_toward(velocity.x, dir * top_speed, accel * delta)
		if state == State.IDLE and cast_pose_remaining <= 0.0:
			facing = 1 if dir > 0.0 else -1
	else:
		velocity.x = move_toward(velocity.x, 0.0, FRICTION * delta)

	jump_buffer -= delta
	if jump_buffer > 0.0 and coyote > 0.0:
		velocity.y = JUMP_VELOCITY
		jump_buffer = 0.0
		coyote = 0.0

func _aim() -> void:
	var direction := _aim_direction()
	aim_pivot.global_rotation = direction.angle()
	if state != State.IDLE:
		facing = 1 if direction.x >= 0.0 else -1
	body.scale.x = facing
	if visual and visual.has_method(&"set_facing"):
		visual.call(&"set_facing", facing)
	if hero_id == ONMYOJI:
		queue_redraw()

func _aim_direction() -> Vector2:
	var direction := aim_pivot.global_position.direction_to(get_global_mouse_position())
	return Vector2(facing, 0) if direction.is_zero_approx() else direction

func _tick_timers(delta: float) -> void:
	heavy_cd = maxf(0.0, heavy_cd - delta)
	spell_cooldown_remaining = maxf(0.0, spell_cooldown_remaining - delta)
	blink_cooldown_remaining = maxf(0.0, blink_cooldown_remaining - delta)
	blink_trail_remaining = maxf(0.0, blink_trail_remaining - delta)
	cast_pose_remaining = maxf(0.0, cast_pose_remaining - delta)
	if state == State.IDLE and combo_timer > 0.0:
		combo_timer -= delta
		if combo_timer <= 0.0:
			combo_step = 0
	if shield_grace_remaining > 0.0:
		shield_grace_remaining = maxf(0.0, shield_grace_remaining - delta)
		if is_zero_approx(shield_grace_remaining):
			shield_grace_remaining = 0.0
			queue_redraw()

func _try_spell() -> void:
	if spell_cooldown_remaining > 0.0:
		return
	var origin := aim_pivot.global_position
	var direction := _aim_direction()
	var center := origin + direction * tuning.spell_distance
	var level := get_parent() as Node2D
	var spell := SPELL.new()
	spell.position = level.to_local(center)
	level.add_child(spell)
	spell.detonate(origin, tuning.spell_radius)
	spell_cooldown_remaining = tuning.spell_cooldown
	cast_pose_remaining = CAST_POSE_DURATION
	facing = 1 if direction.x >= 0.0 else -1
	play_anim(&"light_0", cast_pose_remaining, true)

func _try_blink() -> void:
	if blink_cooldown_remaining > 0.0:
		return
	var direction := signf(Input.get_axis("move_left", "move_right"))
	if direction == 0.0:
		direction = signf(get_global_mouse_position().x - global_position.x)
	if direction == 0.0:
		direction = float(facing)
	var distance := direction * tuning.blink_distance
	var collision := KinematicCollision2D.new()
	if test_move(global_transform, Vector2(distance, 0.0), collision, safe_margin):
		distance = clampf(collision.get_travel().x * direction, 0.0, tuning.blink_distance) * direction
	if absf(distance) < BLINK_MIN_DISTANCE:
		return
	blink_start = global_position
	global_position.x += distance
	force_update_transform()
	reset_physics_interpolation()
	blink_end = global_position
	facing = int(direction)
	blink_cooldown_remaining = tuning.blink_cooldown
	blink_trail_remaining = BLINK_TRAIL_DURATION
	CombatAudio.play(&"blink", global_position)

func _try_light() -> void:
	if state == State.HEAVY:
		return
	if state == State.LIGHT:
		queued_light = true
		return
	if combo_timer <= 0.0:
		combo_step = 0
	_start_light()

func _try_heavy() -> void:
	if state != State.IDLE or heavy_cd > 0.0:
		return
	state = State.HEAVY
	phase = Phase.WINDUP
	attack_speed = maxf(tuning.attack_speed, 0.05)
	state_timer = HEAVY_WINDUP / attack_speed
	swing_hits.clear()
	_set_hitbox_rect(HEAVY_SIZE, HEAVY_DIST)
	play_anim(&"heavy_windup", state_timer, true)
	CombatAudio.play(&"heavy_windup", global_position)

func _start_light() -> void:
	state = State.LIGHT
	phase = Phase.ACTIVE
	attack_speed = maxf(tuning.attack_speed, 0.05)
	state_timer = LIGHT_ACTIVE / attack_speed
	swing_hits.clear()
	_set_hitbox_rect(LIGHT_SIZE[combo_step], LIGHT_DIST[combo_step])
	var clip := StringName("light_%d" % combo_step)
	var anticipation := 1 if attack_speed >= tuning.anticipation_speed_threshold else 2
	play_anim(clip, (LIGHT_ACTIVE + LIGHT_RECOVER) / attack_speed, true, anticipation)
	_play_slash(clip, state_timer)
	CombatAudio.play(&"light_swing", global_position)

func _finish_attack() -> void:
	if state == State.HEAVY:
		heavy_cd = HEAVY_COOLDOWN / attack_speed
		combo_step = 0
		combo_timer = 0.0
	else:
		var finisher := combo_step == 2
		combo_step = (combo_step + 1) % 3
		if queued_light and not finisher:
			queued_light = false
			_start_light()
			return
		combo_timer = 0.0 if finisher else COMBO_WINDOW
	queued_light = false
	state = State.IDLE

func _update_attack(delta: float) -> void:
	if state == State.IDLE:
		return
	if phase == Phase.ACTIVE:
		_process_hits()
	state_timer -= delta
	if state_timer > 0.0:
		return
	match phase:
		Phase.WINDUP:
			phase = Phase.ACTIVE
			state_timer = HEAVY_ACTIVE / attack_speed
			play_anim(&"heavy", (HEAVY_ACTIVE + HEAVY_RECOVER) / attack_speed, true)
			_play_slash(&"heavy", state_timer)
			CombatAudio.play(&"heavy_swing", global_position)
			_process_hits()
			state_timer -= delta
		Phase.ACTIVE:
			phase = Phase.RECOVERY
			var recovery := HEAVY_RECOVER if state == State.HEAVY else LIGHT_RECOVER
			state_timer = recovery / attack_speed
			_stop_slash()
		Phase.RECOVERY:
			_finish_attack()
			if state == State.LIGHT:
				_process_hits()
				state_timer -= delta

func _process_hits() -> void:
	slash_query.transform = hitbox_shape.global_transform
	var contacts := get_world_2d().direct_space_state.intersect_shape(slash_query, 256)
	for contact in contacts:
		var area := contact["collider"] as Area2D
		var id := area.get_instance_id()
		if swing_hits.has(id):
			continue
		if area.is_in_group("enemy_hurtbox"):
			swing_hits[id] = true
			area.get_parent().receive_hit(global_position, state == State.HEAVY)
		elif area.is_in_group("projectile"):
			swing_hits[id] = true
			area.deflect(true)

func _set_hitbox_rect(size: Vector2, dist: float) -> void:
	var shape := slash_query.shape as RectangleShape2D
	shape.size = size
	hitbox.position = Vector2(dist, 0)
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	slash_visual.polygon = PackedVector2Array([
		Vector2(-hx, -hy), Vector2(hx, -hy * 0.3),
		Vector2(hx, hy * 0.3), Vector2(-hx, hy),
	])

func collect_shield() -> bool:
	if is_dead or not tuning.shield_pickups_enabled or shield_charges >= tuning.shield_durability:
		return false
	shield_charges = tuning.shield_durability
	_play_shield_fx(&"shield_pickup")
	shield_changed.emit(shield_charges)
	queue_redraw()
	return true

func receive_hit() -> void:
	if is_dead or shield_grace_remaining > 0.0:
		return
	if shield_charges == 0:
		die()
		return
	shield_charges -= 1
	shield_grace_remaining = maxf(0.0, tuning.shield_grace)
	_play_shield_fx(&"shield_absorb" if shield_charges > 0 else &"shield_break")
	shield_changed.emit(shield_charges)
	queue_redraw()

func die() -> void:
	if is_dead:
		return
	is_dead = true
	velocity = Vector2.ZERO
	hurtbox.set_deferred("monitorable", false)
	_stop_slash()
	play_anim(&"death", 0.0, true)
	CombatAudio.play(&"player_death", global_position)
	body.color = Color(0.4, 0.4, 0.45)
	queue_redraw()
	died.emit()

func _draw() -> void:
	if is_dead:
		return
	if shield_charges > 0 or shield_grace_remaining > 0.0:
		var tint := Color("#83ffd3") if shield_grace_remaining > 0.0 else Color("#428fba")
		draw_arc(Vector2.ZERO, 33.0, 0.0, TAU, 24, tint, 2.0)
	if hero_id == ONMYOJI:
		if blink_trail_remaining > 0.0:
			_draw_blink_trail()
		var center := to_local(aim_pivot.global_position + Vector2.from_angle(aim_pivot.global_rotation) * tuning.spell_distance)
		var tint := Color("#e4c1ff") if spell_cooldown_remaining <= 0.0 else Color(0.64, 0.49, 0.81, 0.38)
		draw_arc(center, 7.0, 0.0, TAU, 12, tint, 1.0)
		draw_rect(Rect2(center - Vector2.ONE, Vector2(2, 2)), tint)

func _draw_blink_trail() -> void:
	var strength := blink_trail_remaining / BLINK_TRAIL_DURATION
	var start := to_local(blink_start)
	var end := to_local(blink_end)
	var mist := Color("#be81ff")
	var light := Color("#f2ddff")
	draw_line(start, end, Color(mist, 0.27 * strength), 11.0)
	for offset in [Vector2(0, -8), Vector2(0, 8)]:
		draw_line(start + offset, end + offset, Color(light, 0.8 * strength), 2.0)
	for endpoint in [start, end]:
		draw_line(endpoint - Vector2(0, 19), endpoint + Vector2(0, 19), Color(light, strength), 3.0)

func _play_slash(clip: StringName, duration: float) -> void:
	if slash_fx and slash_fx.has_method(&"play_clip"):
		slash_fx.call(&"play_clip", clip, duration, true)
	else:
		slash_visual.show()

func _stop_slash() -> void:
	if slash_fx and slash_fx.has_method(&"stop"):
		slash_fx.call(&"stop")
	slash_visual.hide()

func _play_shield_fx(clip: StringName) -> void:
	CombatAudio.play(clip, global_position)
	if shield_fx and shield_fx.has_method(&"play_clip"):
		shield_fx.call(&"play_clip", clip, 0.0, true)

func _animate() -> void:
	if state != State.IDLE or cast_pose_remaining > 0.0:
		return
	if not is_on_floor():
		if levitating:
			play_anim(&"levitate")
		else:
			play_anim(&"jump" if velocity.y < 0.0 else &"fall")
	elif absf(velocity.x) > 12.0:
		play_anim(&"run")
	else:
		play_anim(&"idle")

func play_anim(clip: StringName, duration: float = 0.0, restart: bool = false, anticipation: int = 0) -> void:
	if visual and visual.has_method(&"play_clip"):
		visual.call(&"play_clip", clip, duration, restart, anticipation)
	elif animation and animation.has_animation(clip):
		if restart or animation.current_animation != clip:
			animation.play(clip)
