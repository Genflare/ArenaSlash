class_name EnemyAwareness
extends Node2D
## Samples sight and plans non-combat movement. The enemy owns physics and attack phases.

signal sighting_reported(position: Vector2, radius: float, observed_at: int)

enum PatrolMode { GUARD, PATROL, HIGH_ALERT }
enum State { GUARD, PATROL, PURSUIT, LOST_SIGHT, INVESTIGATE, SEARCH }

const STATE_LABELS := ["Guard", "Patrol", "Pursuit", "Lost sight", "Investigate", "Search"]
const EYE_OFFSET := Vector2(0, -14)
const TARGET_OFFSET := Vector2(0, -7)
const ARRIVAL_RADIUS := 24.0
const PATROL_ARRIVAL := 8.0
const GUARD_TURN_TIME := 0.90
const INVESTIGATE_PROGRESS := 8.0
const INVESTIGATE_STALL := 0.80
const SPOTTER_MARK := Color("#fbc781")
const DIRECT_MARK := Color("#ff9687")
const SEARCH_MARK := Color("#92dfcc")
const REPORT_MARK := Color("#a2b9ff")

var state: State = State.GUARD
var direct_sight := false
var known_position := Vector2.ZERO
var report_driven := false
var move_goal := Vector2.ZERO
var movement_scale := 0.0
var desired_facing := 1
var lane_min: float
var lane_max: float

var _profile: EnemyAwarenessProfile
var _home: Vector2
var _route := PackedVector2Array()
var _route_index := 0
var _patrol_mode: int
var _hold_lane := false
var _state_time := 0.0
var _sight_timer := 0.0
var _patrol_pause := 0.0
var _guard_turn := 0.0
var _last_contact_at := -1
var _report_wait := 0.0
var _last_report_position := Vector2.ZERO
var _new_contact_pending := false
var _progress_remaining := 0.0
var _stall_elapsed := 0.0
var _search_origin := Vector2.ZERO
var _search_side := 1
var _debug_enabled := false
var _debug_target := Vector2.ZERO

func configure(profile: EnemyAwarenessProfile, home: Vector2, patrol_mode: int, waypoints: PackedVector2Array, hold_lane: bool, starting_facing: int) -> void:
	_profile = profile
	_home = home
	_patrol_mode = patrol_mode
	_hold_lane = hold_lane
	desired_facing = starting_facing
	move_goal = home
	known_position = home
	_route = waypoints.duplicate()
	if _route.size() == 1 and _route[0].distance_to(home) > ARRIVAL_RADIUS:
		_route.append(home)
	elif _route.size() < 2:
		_route = PackedVector2Array([home + Vector2(-64, 0), home + Vector2(64, 0)])
	lane_min = home.x
	lane_max = home.x
	var nearest := INF
	for index in _route.size():
		var point := _route[index]
		lane_min = minf(lane_min, point.x)
		lane_max = maxf(lane_max, point.x)
		var distance := home.distance_squared_to(point)
		if distance < nearest:
			nearest = distance
			_route_index = index
	var stagger := float(get_instance_id() % 7) / 7.0
	_sight_timer = _sample_interval() * stagger
	z_index = 5
	_resume_route()
	queue_redraw()

func tick(delta: float, player: Node2D, facing: int, debug_enabled: bool) -> void:
	_state_time += delta
	_report_wait = maxf(0.0, _report_wait - delta)
	_sight_timer -= delta
	if _sight_timer <= 0.0:
		_sight_timer = _sample_interval()
		_sample_player(player, facing)

	var actor_position := global_position
	move_goal = actor_position
	movement_scale = 0.0
	match state:
		State.GUARD:
			_guard(delta)
		State.PATROL:
			_patrol(delta)
		State.PURSUIT:
			move_goal = known_position
		State.LOST_SIGHT:
			_travel_to(known_position, 1.0)
			if _state_time >= _profile.sight_loss_grace:
				_begin_investigate()
		State.INVESTIGATE:
			_investigate(delta)
		State.SEARCH:
			_search(delta)

	if debug_enabled or _debug_enabled:
		_debug_enabled = debug_enabled
		queue_redraw()

func receive_report(position: Vector2, observed_at: int) -> void:
	if direct_sight or observed_at <= _last_contact_at:
		return
	_last_contact_at = observed_at
	known_position = position
	report_driven = true
	_begin_investigate()

func clear_firing_line(player: Node2D, muzzle: Vector2, facing: int) -> bool:
	if not can_start_attack(player, facing):
		return false
	return _clear_ray(muzzle, player.global_position + TARGET_OFFSET, Layers.SIGHT_BLOCKER_BIT | Layers.WORLD_BIT)

func can_start_attack(player: Node2D, facing: int) -> bool:
	return direct_sight and _can_see(player, facing)

func _sample_player(player: Node2D, facing: int) -> void:
	var previously_sighted := direct_sight
	if is_instance_valid(player):
		_debug_target = player.global_position + TARGET_OFFSET
	direct_sight = _can_see(player, facing)
	if direct_sight:
		var observed_at := Time.get_ticks_msec()
		known_position = player.global_position
		_last_contact_at = observed_at
		report_driven = false
		if not previously_sighted:
			_new_contact_pending = true
			_set_state(State.PURSUIT)
		_report_sighting(observed_at)
	elif previously_sighted:
		_set_state(State.LOST_SIGHT)

func _can_see(player: Node2D, facing: int) -> bool:
	if not is_instance_valid(player):
		return false
	var eye := global_position + EYE_OFFSET
	var target := player.global_position + TARGET_OFFSET
	var offset := target - eye
	if offset.length_squared() > _profile.sight_range * _profile.sight_range:
		return false
	var cone := _profile.sight_cone
	if _patrol_mode == PatrolMode.HIGH_ALERT:
		cone += _profile.high_alert_cone_bonus
	if state == State.PURSUIT or state == State.LOST_SIGHT:
		cone = maxf(cone, 220.0)
	var forward := Vector2(float(facing), 0)
	if not offset.is_zero_approx() and forward.dot(offset.normalized()) < cos(deg_to_rad(minf(cone, 360.0) * 0.5)):
		return false
	return _clear_ray(eye, target, Layers.SIGHT_BLOCKER_BIT)

func _clear_ray(origin: Vector2, target: Vector2, mask: int) -> bool:
	if origin.is_equal_approx(target):
		return true
	var ray := PhysicsRayQueryParameters2D.create(origin, target, mask)
	ray.hit_from_inside = true
	return get_world_2d().direct_space_state.intersect_ray(ray).is_empty()

func _report_sighting(observed_at: int) -> void:
	if _profile.alert_radius <= 0.0 or _report_wait > 0.0:
		return
	if not _new_contact_pending and known_position.distance_to(_last_report_position) < _profile.alert_update_distance:
		return
	_new_contact_pending = false
	_last_report_position = known_position
	_report_wait = _profile.alert_interval
	sighting_reported.emit(known_position, _profile.alert_radius, observed_at)

func _sample_interval() -> float:
	if _patrol_mode == PatrolMode.HIGH_ALERT:
		return _profile.sight_interval * _profile.high_alert_interval_scale
	return _profile.sight_interval

func _set_state(value: State) -> void:
	state = value
	_state_time = 0.0

func _begin_investigate() -> void:
	_set_state(State.INVESTIGATE)
	_reset_progress()

func _investigate(delta: float) -> void:
	var remaining := absf(_lane_x(known_position.x) - global_position.x)
	if remaining <= ARRIVAL_RADIUS or _state_time >= _profile.investigate_timeout or _progress_stalled(remaining, delta):
		_begin_search()
		_search(delta)
		return
	_travel_to(known_position, 1.0)

func _begin_search() -> void:
	_set_state(State.SEARCH)
	_search_origin = global_position
	_search_side = -desired_facing
	_reset_progress()

func _search(delta: float) -> void:
	if _state_time >= _profile.search_time:
		_resume_route()
		return
	var target_x := _lane_x(_search_origin.x + _profile.search_radius * _search_side)
	var distance := absf(target_x - global_position.x)
	if distance < PATROL_ARRIVAL or _progress_stalled(distance, delta):
		_search_side *= -1
		target_x = _lane_x(_search_origin.x + _profile.search_radius * _search_side)
		_reset_progress()
	if absf(target_x - global_position.x) < PATROL_ARRIVAL:
		desired_facing = -1 if int(_state_time / GUARD_TURN_TIME) % 2 == 0 else 1
		return
	_travel_to(Vector2(target_x, global_position.y), 0.8)

func _resume_route() -> void:
	report_driven = false
	_guard_turn = GUARD_TURN_TIME
	_patrol_pause = 0.0
	_reset_progress()
	_set_state(State.GUARD if _patrol_mode == PatrolMode.GUARD else State.PATROL)

func _guard(delta: float) -> void:
	if absf(global_position.x - _home.x) > PATROL_ARRIVAL:
		_travel_to(_home, _profile.patrol_speed)
		return
	_guard_turn -= delta
	if _guard_turn <= 0.0:
		_guard_turn = GUARD_TURN_TIME
		desired_facing *= -1

func _patrol(delta: float) -> void:
	if _patrol_pause > 0.0:
		_patrol_pause -= delta
		return
	var speed := _profile.high_alert_speed if _patrol_mode == PatrolMode.HIGH_ALERT else _profile.patrol_speed
	var distance := absf(_route[_route_index].x - global_position.x)
	if distance < PATROL_ARRIVAL or _progress_stalled(distance, delta):
		_route_index = (_route_index + 1) % _route.size()
		_reset_progress()
		if _patrol_mode != PatrolMode.HIGH_ALERT:
			_patrol_pause = _profile.patrol_pause
			return
	_travel_to(_route[_route_index], speed)

func _reset_progress() -> void:
	_progress_remaining = INF
	_stall_elapsed = 0.0

func _progress_stalled(remaining: float, delta: float) -> bool:
	if remaining <= _progress_remaining - INVESTIGATE_PROGRESS:
		_progress_remaining = remaining
		_stall_elapsed = 0.0
	else:
		_stall_elapsed += delta
	return _stall_elapsed >= INVESTIGATE_STALL

func _travel_to(point: Vector2, speed: float) -> void:
	move_goal = Vector2(_lane_x(point.x), global_position.y)
	if not is_equal_approx(move_goal.x, global_position.x):
		desired_facing = 1 if move_goal.x > global_position.x else -1
		movement_scale = speed

func _lane_x(x: float) -> float:
	return clampf(x, lane_min, lane_max) if _hold_lane else x

func _draw() -> void:
	if _patrol_mode == PatrolMode.HIGH_ALERT:
		draw_rect(Rect2(-4, -32, 8, 2), SPOTTER_MARK)
		draw_rect(Rect2(-2, -34, 4, 1), SPOTTER_MARK)
	if not _debug_enabled:
		return
	var color := DIRECT_MARK if direct_sight else (REPORT_MARK if report_driven else SEARCH_MARK)
	draw_string(ThemeDB.fallback_font, Vector2(-26, -40), STATE_LABELS[state], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, color)
	draw_line(EYE_OFFSET, to_local(_debug_target), Color(color, 0.58), 1.0)
	if state in [State.PURSUIT, State.LOST_SIGHT, State.INVESTIGATE, State.SEARCH]:
		var target := to_local(known_position)
		draw_circle(target, 5.0, color, false, 2.0)
		draw_line(Vector2.ZERO, to_local(move_goal), Color(color, 0.7), 1.0)
