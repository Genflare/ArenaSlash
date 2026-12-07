@tool
extends StaticBody2D

const FRAME := Color("#26253b")
const STEEL := Color("#3a3950")
const CLOSED := Color("#ffaf63")
const OPEN := Color("#73dec6")

@export var starts_closed := true:
	set(value):
		starts_closed = value
		if Engine.is_editor_hint() and is_node_ready():
			set_closed(value)
## Gate artwork is fitted to a 52 × 264 px box anchored at the bottom center.
@export var closed_artwork: Texture2D:
	set(value):
		closed_artwork = value
		queue_redraw()
@export var open_artwork: Texture2D:
	set(value):
		open_artwork = value
		queue_redraw()

var _closed := false
@onready var _blocker: CollisionShape2D = get_node_or_null("Barrier") as CollisionShape2D


func _ready() -> void:
	collision_layer = Layers.WORLD_BIT | Layers.SIGHT_BLOCKER_BIT
	if _blocker == null:
		var shape := RectangleShape2D.new()
		shape.size = Vector2(26, 740)
		_blocker = CollisionShape2D.new()
		_blocker.shape = shape
		_blocker.position.y = -370.0
		add_child(_blocker)
	_closed = starts_closed
	_blocker.disabled = not starts_closed
	queue_redraw()


func set_closed(closed: bool) -> void:
	_closed = closed
	if _blocker != null:
		_blocker.set_deferred("disabled", not closed)
	queue_redraw()


func _draw() -> void:
	for stripe in range(-35, 37, 12):
		draw_rect(Rect2(stripe, 1, 6, 8), CLOSED.darkened(0.35))
	var skin := closed_artwork if _closed else open_artwork
	if skin != null:
		draw_texture_rect(skin, Rect2(-26, -264, 52, 264), false)
		return
	var lamp := CLOSED if _closed else OPEN
	draw_rect(Rect2(-22, -264, 44, 16), FRAME)
	draw_rect(Rect2(-18, -258, 36, 4), STEEL)
	draw_rect(Rect2(-16, -249, 32, 12), FRAME)
	draw_rect(Rect2(-12, -246, 24, 4), lamp)
	draw_rect(Rect2(-17, -238, 4, 237), STEEL)
	draw_rect(Rect2(13, -238, 4, 237), STEEL)
	draw_rect(Rect2(-26, -10, 52, 10), FRAME)
	draw_rect(Rect2(-12, -5, 24, 3), lamp)
	if _closed:
		draw_rect(Rect2(-10, -238, 20, 229), Color("#392539"))
		for stripe_y in range(-231, -12, 16):
			draw_rect(Rect2(-9, stripe_y, 18, 3), Color("#b36358"))
		draw_rect(Rect2(-2, -234, 4, 222), CLOSED)
