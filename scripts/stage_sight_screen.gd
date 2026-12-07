@tool
extends StaticBody2D
## A rooftop screen blocks sight while characters pass behind it.

@export_range(32, 512, 1) var span := 104:
	set(value):
		span = maxi(value, 32)
		_sync_cover()
@export_range(28, 320, 1) var height := 94:
	set(value):
		height = maxi(value, 28)
		_sync_cover()
@export var accent := Color("#7edac6"):
	set(value):
		accent = value
		queue_redraw()
## Adds world collision to the sight blocker. Keep a route around solid cover.
@export var blocks_movement := false:
	set(value):
		blocks_movement = value
		_sync_cover()
## Optional artwork fitted to the same rectangle that blocks sight.
@export var artwork: Texture2D:
	set(value):
		artwork = value
		queue_redraw()

@onready var _cover: CollisionShape2D = get_node_or_null("CoverShape") as CollisionShape2D


func _ready() -> void:
	collision_mask = 0
	if _cover == null:
		_cover = CollisionShape2D.new()
		_cover.shape = RectangleShape2D.new()
		add_child(_cover)
	_sync_cover()


func _sync_cover() -> void:
	if _cover != null:
		collision_layer = Layers.SIGHT_BLOCKER_BIT
		if blocks_movement:
			collision_layer |= Layers.WORLD_BIT
		_cover.position.y = -height * 0.5
		(_cover.shape as RectangleShape2D).size = Vector2(span, height)
	queue_redraw()


func _draw() -> void:
	var left := -span * 0.5
	var top := -float(height)
	if artwork != null:
		draw_texture_rect(artwork, Rect2(left, top, span, height), false)
		return
	var frame := Color("#1a2031")
	var trim := Color("#48485d")
	draw_rect(Rect2(left, top, span, height - 5), frame)
	draw_rect(Rect2(left + 7, top + 7, span - 14, height - 21), Color("#2c2d43"))
	draw_rect(Rect2(left, top, span, 4), trim)
	draw_rect(Rect2(left + 5, top + 5, span - 10, 3), accent.darkened(0.37))
	for slat in range(14, height - 12, 9):
		draw_rect(Rect2(left + 10, top + slat, span - 20, 2), trim)
	for x in [left + 3, -left - 7]:
		draw_rect(Rect2(x, top + 3, 4, height - 3), trim)
		draw_rect(Rect2(x - 3, -8, 10, 8), frame)
	draw_rect(Rect2(-7, top + 10, 14, 4), accent)
