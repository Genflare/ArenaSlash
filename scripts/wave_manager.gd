extends Node
## Runs authored opening encounters and the endless recipe in either mode.

signal wave_started(wave: int)
signal count_changed(alive: int)
signal status_changed(title: String, instruction: String)
signal enemy_defeated(kind: int, shielded: bool)
signal last_enemy_hint_changed(hint: String)
signal wave_cleared
signal opening_cleared

const ENEMY_SCENE := preload("res://scenes/Enemy.tscn")

enum Phase { DORMANT, TRAVEL, FIGHTING, RESTING, STOPPED }
enum Unit { MELEE, RANGED, BOMBER, SHIELDED }
enum PatrolMode { GUARD, PATROL, HIGH_ALERT }

const OPENING_ROSTERS := [
	[Unit.MELEE, Unit.MELEE],
	[Unit.SHIELDED, Unit.RANGED],
	[Unit.BOMBER, Unit.MELEE, Unit.RANGED],
]
const ROOM_NAMES := ["Outer Roof", "Relay Walk", "Overwatch"]
const ROOM_HINTS := [
	"Watch the melee windup.",
	"Heavy cuts through shields. Slash incoming shots.",
	"Cut the fuse or sprint clear.",
]
const MIN_SPAWN_DISTANCE := 170.0
const NEAR_SPAWN_DISTANCE := 850.0
const LAST_ENEMY_HINT_DELAY := 3.0


class SpawnPool:
	var ground: Array[Node2D] = []
	var air: Array[Node2D] = []
	var next_ground := 0
	var next_air := 0

var wave := 0
var phase := Phase.DORMANT
var _tuning: RunTuning
var _scrolling := false
var _room_index := -1
var _rooms: Array[Node2D] = []
var _room_spawns: SpawnPool
var _rooftops: Array[SpawnPool] = []
var _next_rooftop := 0
var _living: Array[Node2D] = []
var _intro_queue: Array[int] = []
var _remaining: Array[int] = [0, 0, 0]
var _recipe_index := 0
var _reported_alive := -1
var _last_spawn := INF
var _rest_elapsed := 0.0
var _high_alert_credit := 0
var _sharing_sighting := false
var _last_enemy: Node2D
var _last_enemy_elapsed := 0.0
var _last_enemy_hint := ""


func configure(tuning: RunTuning, scrolling: bool) -> void:
	_tuning = tuning
	_scrolling = scrolling


func is_playing() -> bool:
	return phase == Phase.TRAVEL or phase == Phase.FIGHTING


func start() -> void:
	if phase != Phase.DORMANT:
		return
	_report_count()
	_place_shield_pickup()
	if _scrolling:
		_rooms = _children_2d(get_node_or_null("../Encounters"))
		phase = Phase.TRAVEL
		status_changed.emit("Outer Roof", "Move right to enter.")
	else:
		_room_spawns = _spawn_pool(get_node_or_null("../Spawns"))
		phase = Phase.RESTING
		_rest_elapsed = INF
		_start_endless_wave()


func stop() -> void:
	phase = Phase.STOPPED
	_clear_last_enemy_hint()
	_clear_projectiles()


func _physics_process(delta: float) -> void:
	match phase:
		Phase.TRAVEL:
			_check_room_entry()
		Phase.FIGHTING:
			_prune_defeated()
			_last_spawn += delta
			_spawn_ready_units()
			_report_count()
			_update_last_enemy_hint(delta)
			if _living.is_empty() and not _has_pending_units():
				_finish_wave()
		Phase.RESTING:
			_rest_elapsed += delta
			if _rest_elapsed >= _tuning.wave_rest:
				_start_endless_wave()


func _check_room_entry() -> void:
	var room := _rooms[_room_index + 1]
	var entry := room.get_node("Enter") as Marker2D
	var player := _player()
	if player == null or player.global_position.x < entry.global_position.x:
		return

	_room_index += 1
	_set_gate(room, "EntryGate", true)
	_room_spawns = _spawn_pool(room)
	if _room_index == _rooms.size() - 1:
		for rooftop in _children_2d(room.get_node_or_null("Endless")):
			_rooftops.append(_spawn_pool(rooftop))
	_intro_queue.clear()
	for group in range(_tuning.opening_groups):
		_intro_queue.append_array(OPENING_ROSTERS[_room_index])
	status_changed.emit(ROOM_NAMES[_room_index], ROOM_HINTS[_room_index])
	_begin_wave()


func _start_endless_wave() -> void:
	var next_wave := wave + 1
	var first_recipe_wave := OPENING_ROSTERS.size() + 1 if _scrolling else 1
	var growth_wave := next_wave - first_recipe_wave
	var bomber_growth_wave := growth_wave if _scrolling else maxi(0, next_wave - 3)
	var melee := _scaled_count(_tuning.melee_count, _tuning.melee_growth, growth_wave)
	var air_count := _endless_air_count()
	var ranged := 0
	if air_count > 0:
		ranged = _scaled_count(_tuning.ranged_count, _tuning.ranged_growth, growth_wave)
	var bombers := _scaled_count(_tuning.bomber_count, _tuning.bomber_growth, bomber_growth_wave)
	if not _scrolling:
		ranged = mini(ranged, maxi(air_count, _tuning.ranged_count))
		bombers = mini(bombers, maxi(4, _tuning.bomber_count))
		if next_wave < 3 and melee + ranged > 0:
			bombers = 0
	if melee + ranged + bombers == 0:
		return

	_remaining = [melee, ranged, bombers]
	_recipe_index = 0
	_begin_wave()


func _scaled_count(base: int, growth: float, elapsed_waves: int) -> int:
	if base == 0:
		return 0
	return base + floori(growth * elapsed_waves + 0.00001)


func _begin_wave() -> void:
	wave += 1
	phase = Phase.FIGHTING
	_clear_last_enemy_hint()
	_last_spawn = INF
	wave_started.emit(wave)
	_spawn_ready_units()
	_report_count()


func _finish_wave() -> void:
	wave_cleared.emit()
	_clear_last_enemy_hint()
	if _scrolling and _room_index < _rooms.size() - 1:
		_set_gate(_rooms[_room_index], "ExitGate", false)
		_clear_projectiles()
		phase = Phase.TRAVEL
		status_changed.emit(ROOM_NAMES[_room_index], "Route open. Move right.")
		return

	if _scrolling and wave == OPENING_ROSTERS.size():
		opening_cleared.emit()
		status_changed.emit("Overwatch", "Endless waves are active across both rooftops.")
	phase = Phase.RESTING
	_rest_elapsed = 0.0


func _spawn_ready_units() -> void:
	var cap := _tuning.living_cap
	while _has_pending_units() and (cap == 0 or _living.size() < cap):
		if _last_spawn < _tuning.spawn_interval:
			return
		_spawn(_take_next_unit())
		_last_spawn = 0.0


func _has_pending_units() -> bool:
	return not _intro_queue.is_empty() or _remaining[0] + _remaining[1] + _remaining[2] > 0


func _take_next_unit() -> int:
	if not _intro_queue.is_empty():
		return _intro_queue.pop_front()
	for offset in range(_remaining.size()):
		var index := (_recipe_index + offset) % _remaining.size()
		if _remaining[index] > 0:
			_remaining[index] -= 1
			_recipe_index = (index + 1) % _remaining.size() if _scrolling else index
			return index
	return Unit.MELEE


func _spawn(unit: int) -> void:
	var enemy = ENEMY_SCENE.instantiate()
	enemy.tuning = _tuning
	match unit:
		Unit.RANGED:
			enemy.kind = enemy.Kind.RANGED
		Unit.BOMBER:
			enemy.kind = enemy.Kind.BOMBER
		_:
			enemy.kind = enemy.Kind.MELEE
			enemy.has_shield = unit == Unit.SHIELDED or (
				wave >= 2 and not (_scrolling and wave <= OPENING_ROSTERS.size())
				and randf() < _tuning.shielded_enemy_chance
			)

	var marker := _select_marker(unit == Unit.RANGED)
	if marker != null:
		enemy.position = (get_parent() as Node2D).to_local(marker.global_position)
		enemy.patrol_route = _patrol_route(marker)
		enemy.facing = _initial_facing(marker.global_position, enemy.facing)
	enemy.patrol_mode = _take_patrol_mode()
	enemy.defeated.connect(enemy_defeated.emit)
	enemy.sighting_reported.connect(_share_sighting.bind(enemy))
	_living.append(enemy)
	get_parent().add_child(enemy)


func _take_patrol_mode() -> int:
	if _scrolling and wave <= OPENING_ROSTERS.size():
		return PatrolMode.GUARD if wave == 1 else PatrolMode.PATROL
	var percentage := clampi(_tuning.high_alert_percent, 0, 100)
	_high_alert_credit += percentage
	if _high_alert_credit >= 100:
		_high_alert_credit -= 100
		return PatrolMode.HIGH_ALERT
	return PatrolMode.PATROL


func _share_sighting(position: Vector2, radius: float, observed_at: int, source: Node2D) -> void:
	if phase != Phase.FIGHTING or _sharing_sighting or radius <= 0.0:
		return
	if not is_instance_valid(source) or source.is_dead or not _living.has(source):
		return
	_sharing_sighting = true
	var radius_squared := radius * radius
	for ally in _living:
		if ally == source or not is_instance_valid(ally) or ally.is_dead:
			continue
		if ally.global_position.distance_squared_to(source.global_position) <= radius_squared:
			ally.hear_alert(position, observed_at)
	_sharing_sighting = false


func _select_marker(ranged: bool) -> Node2D:
	if wave <= OPENING_ROSTERS.size() or _rooftops.is_empty():
		return _choose_spawn(_room_spawns, ranged, true)

	for offset in range(_rooftops.size()):
		var index := (_next_rooftop + offset) % _rooftops.size()
		var marker := _choose_spawn(_rooftops[index], ranged, false)
		if marker != null:
			_next_rooftop = (index + 1) % _rooftops.size()
			return marker
	return _choose_spawn(_room_spawns, ranged, true)


func _choose_spawn(pool: SpawnPool, ranged: bool, allow_close: bool) -> Node2D:
	var use_air := ranged and not pool.air.is_empty()
	var markers := pool.air if use_air else pool.ground
	if markers.is_empty():
		return null
	if not _scrolling:
		return markers.pick_random()
	var start_index := pool.next_air if use_air else pool.next_ground
	var index := _find_spawn_index(markers, start_index, _player(), allow_close)
	if index < 0:
		return null
	if use_air:
		pool.next_air = index + 1
	else:
		pool.next_ground = index + 1
	return markers[index]


func _find_spawn_index(markers: Array[Node2D], start_index: int, player: Node2D, allow_close: bool) -> int:
	if player == null:
		return start_index % markers.size()
	var nearest_safe := -1
	var nearest_distance := INF
	var farthest := -1
	var farthest_distance := -1.0
	for offset in range(markers.size()):
		var index := (start_index + offset) % markers.size()
		var distance := absf(markers[index].global_position.x - player.global_position.x)
		if distance >= MIN_SPAWN_DISTANCE and distance <= NEAR_SPAWN_DISTANCE:
			return index
		if distance >= MIN_SPAWN_DISTANCE and distance < nearest_distance:
			nearest_safe = index
			nearest_distance = distance
		if distance > farthest_distance:
			farthest = index
			farthest_distance = distance
	if nearest_safe >= 0:
		return nearest_safe
	return farthest if allow_close else -1


func _initial_facing(spawn_position: Vector2, default_facing: int) -> int:
	var player := _player()
	if player == null or is_equal_approx(player.global_position.x, spawn_position.x):
		return default_facing
	return 1 if player.global_position.x > spawn_position.x else -1


func _patrol_route(marker: Node2D) -> PackedVector2Array:
	var route := PackedVector2Array()
	var container: Node2D
	if marker is StageSpawn:
		container = marker.patrol_route
	var route_path: Variant = marker.get_meta(&"route", NodePath())
	if container == null and route_path is NodePath and not route_path.is_empty():
		container = marker.get_node_or_null(route_path)
	for waypoint in _children_2d(container):
		route.append(waypoint.global_position)
	return route


func _prune_defeated() -> void:
	for index in range(_living.size() - 1, -1, -1):
		var enemy = _living[index]
		if not is_instance_valid(enemy) or enemy.is_dead:
			_living.remove_at(index)


func _report_count() -> void:
	if _reported_alive != _living.size():
		_reported_alive = _living.size()
		count_changed.emit(_reported_alive)


func _update_last_enemy_hint(delta: float) -> void:
	if _living.size() != 1 or _has_pending_units():
		_clear_last_enemy_hint()
		return
	if _last_enemy != _living[0]:
		_clear_last_enemy_hint()
		_last_enemy = _living[0]
	_last_enemy_elapsed += delta
	if _last_enemy_elapsed < LAST_ENEMY_HINT_DELAY:
		return
	var player := _player()
	if player == null:
		return
	var offset := _last_enemy.global_position - player.global_position
	var hint := "Last enemy is nearby."
	if absf(offset.x) >= 80.0:
		hint = "Last enemy is east." if offset.x > 0.0 else "Last enemy is west."
	elif offset.y <= -60.0:
		hint = "Last enemy is above."
	_set_last_enemy_hint(hint)


func _clear_last_enemy_hint() -> void:
	_last_enemy = null
	_last_enemy_elapsed = 0.0
	_set_last_enemy_hint("")


func _set_last_enemy_hint(hint: String) -> void:
	if _last_enemy_hint != hint:
		_last_enemy_hint = hint
		last_enemy_hint_changed.emit(hint)


func _spawn_pool(container: Node) -> SpawnPool:
	var pool := SpawnPool.new()
	if container != null:
		pool.ground = _children_2d(container.get_node_or_null("Ground"))
		pool.air = _children_2d(container.get_node_or_null("Air"))
	return pool


func _endless_air_count() -> int:
	if _rooftops.is_empty():
		return _room_spawns.air.size()
	var total := 0
	for rooftop in _rooftops:
		total += rooftop.air.size()
	return total


func _children_2d(container: Node) -> Array[Node2D]:
	var found: Array[Node2D] = []
	if container != null:
		for child in container.get_children():
			if child is Node2D:
				found.append(child)
	return found


func _player() -> Node2D:
	return get_tree().get_first_node_in_group("player") as Node2D


func _place_shield_pickup() -> void:
	var marker := get_node_or_null("../ShieldPickupSpawn") as Marker2D
	if marker == null:
		return
	var scene := load("res://scenes/ShieldPickup.tscn") as PackedScene
	var pickup = scene.instantiate()
	pickup.tuning = _tuning
	pickup.position = (get_parent() as Node2D).to_local(marker.global_position)
	get_parent().add_child(pickup)


func _set_gate(room: Node2D, path: NodePath, closed: bool) -> void:
	var gate = room.get_node_or_null(path)
	if gate != null:
		gate.set_closed(closed)


func _clear_projectiles() -> void:
	for projectile in get_tree().get_nodes_in_group("projectile"):
		if projectile.get_parent() == get_parent():
			projectile.deflect()
