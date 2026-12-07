@tool
extends Node2D

@export var title := "ROOF":
	set(value):
		title = value
		queue_redraw()
@export var badge := "01":
	set(value):
		badge = value
		queue_redraw()
@export_range(92, 512, 1) var span := 163:
	set(value):
		span = maxi(value, 92)
		queue_redraw()
@export var accent := Color("#78d9c2"):
	set(value):
		accent = value
		queue_redraw()

func _draw() -> void:
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(0, 0, span, 34), Color("#1f2133"))
	draw_rect(Rect2(0, 0, 2, 34), accent)
	draw_rect(Rect2(7, 8, 23, 18), accent)
	draw_string(font, Vector2(9, 22), badge, HORIZONTAL_ALIGNMENT_CENTER, 19, 12, Color("#121522"))
	draw_string(font, Vector2(37, 22), title, HORIZONTAL_ALIGNMENT_LEFT, span - 42, 13, accent)
