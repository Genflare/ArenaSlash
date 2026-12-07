class_name EnemyAwarenessProfile
extends Resource
## Inspector defaults for one enemy archetype. All distances are world pixels.

@export_range(64.0, 1200.0, 1.0) var sight_range := 360.0
@export_range(20.0, 360.0, 1.0) var sight_cone := 120.0
@export_range(0.025, 0.25, 0.005) var sight_interval := 0.10
@export_range(0.0, 1.0, 0.01) var sight_loss_grace := 0.20

@export_range(0.5, 10.0, 0.1) var investigate_timeout := 3.0
@export_range(0.25, 8.0, 0.05) var search_time := 3.0
@export_range(24.0, 512.0, 1.0) var search_radius := 110.0

@export_range(0.0, 1200.0, 1.0) var alert_radius := 250.0
@export_range(0.1, 5.0, 0.1) var alert_interval := 1.5
@export_range(8.0, 512.0, 1.0) var alert_update_distance := 96.0

@export_range(0.1, 1.5, 0.05) var patrol_speed := 0.55
@export_range(0.0, 3.0, 0.05) var patrol_pause := 0.30
@export_range(0.1, 1.5, 0.05) var high_alert_speed := 0.95
@export_range(0.25, 1.0, 0.05) var high_alert_interval_scale := 0.65
@export_range(0.0, 90.0, 1.0) var high_alert_cone_bonus := 25.0
