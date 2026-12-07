@tool
extends StaticBody2D

@export_range(32, 1024, 1) var span := 184:
	set(value):
		span = maxi(value, 32)
		_sync_surface()
@export var accent := Color("#79d1c0"):
	set(value):
		accent = value
		queue_redraw()
## Optional artwork fitted to the platform's 38 px visual height.
@export var artwork: Texture2D:
	set(value):
		artwork = value
		queue_redraw()

@onready var _surface: CollisionShape2D = get_node_or_null("Surface") as CollisionShape2D


func _ready() -> void:
	if _surface == null:
		_surface = CollisionShape2D.new()
		_surface.shape = RectangleShape2D.new()
		_surface.position.y = 7.0
		_surface.one_way_collision = true
		add_child(_surface)
	_sync_surface()


func _sync_surface() -> void:
	if _surface != null:
		(_surface.shape as RectangleShape2D).size = Vector2(span, 14)
	queue_redraw()


func _draw() -> void:
	var edge := -span * 0.5
	if artwork != null:
		draw_texture_rect(artwork, Rect2(edge, 0, span, 38), false)
		return
	draw_rect(Rect2(edge, 0, span, 16), Color("#252b42"))
	draw_rect(Rect2(edge, 0, span, 2), accent)
	draw_rect(Rect2(edge, 4, span, 4), Color("#404960"))
	draw_rect(Rect2(edge + 12, 16, 8, 22), Color("#282d44"))
	draw_rect(Rect2(-edge - 20, 16, 8, 22), Color("#282d44"))
	for x in range(24, span - 20, 30):
		draw_rect(Rect2(edge + x, 11, 10, 3), accent.darkened(0.55))
