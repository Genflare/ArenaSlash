@tool
extends Node2D

const CORAL := Color("#f88b7a")

@export_range(400, 12000, 1) var stage_width := 5600:
	set(value):
		stage_width = maxi(value, 400)
		_redraw_scenery()
@export var floor_y := 460:
	set(value):
		floor_y = value
		queue_redraw()
@export var sky_top := Color("#141729"):
	set(value):
		sky_top = value
		_redraw_scenery()
@export var sky_bottom := Color("#594459"):
	set(value):
		sky_bottom = value
		_redraw_scenery()

@onready var _sky: Node2D = $Sky

func _ready() -> void:
	_sky.draw.connect(_draw_sky)
	_redraw_scenery()

func _redraw_scenery() -> void:
	queue_redraw()
	if _sky != null:
		_sky.queue_redraw()

func _draw() -> void:
	_draw_skyline(86, 44, 371, Color("#232436"), Color("#333247"), Color("#505069"))
	_draw_skyline(206, 63, 420, Color("#191b2a"), Color("#292d42"), Color("#2e535e"))
	_draw_floor()

func _draw_sky() -> void:
	for band in range(15):
		_sky.draw_rect(Rect2(0, -110 + band * 38, stage_width, 38), sky_top.lerp(sky_bottom, band / 14.0))
	for i in range(110):
		var x := (i * 277 + 42) % stage_width
		var y := (i * 97 + 43) % 252 - 100
		_sky.draw_rect(Rect2(x, y, 2 if i % 5 == 0 else 1, 2), Color("#88819c"))
	for i in range(54):
		var x := (i * 193 + 123) % stage_width
		var y := (i * 47 + 76) % 210 + 75
		_sky.draw_rect(Rect2(x, y, 28 + i % 5 * 12, 2), Color("#765967"))

func _draw_skyline(
		interval: int, building_width: int, baseline: int,
		wall: Color, trim: Color, window: Color
) -> void:
	for i in range(ceili(stage_width / float(interval))):
		var x := i * interval + (i * 19) % 41 - 20
		var height := 76 + (i * 41 + interval * 9) % 208
		var y := baseline - height
		var span := building_width + (i * 7) % 39
		draw_rect(Rect2(x, y, span, height), wall)
		draw_rect(Rect2(x, y, span, 3), trim)
		draw_rect(Rect2(x + 8, y - 9, span - 19, 9), wall)
		if i % 3 == 0:
			draw_rect(Rect2(x + span - 15, y - 26, 2, 26), trim)
			draw_rect(Rect2(x + span - 16, y - 29, 4, 3), CORAL.darkened(0.35))
		for row in range(13, height - 12, 18):
			for col in range(8, span - 8, 12):
				if (i * 13 + row * 7 + col) % 7 < 3:
					draw_rect(Rect2(x + col, y + row, 4, 8), window)
		draw_rect(Rect2(x + span - 5, y + 7, 2, height - 8), trim.darkened(0.2))

func _draw_floor() -> void:
	draw_rect(Rect2(0, floor_y, stage_width, 164), Color("#171a2b"))
	draw_rect(Rect2(0, floor_y, stage_width, 4), Color("#54526a"))
	draw_rect(Rect2(0, floor_y + 9, stage_width, 6), Color("#272d43"))
	draw_rect(Rect2(0, floor_y + 33, stage_width, 7), Color("#302a42"))
	draw_rect(Rect2(0, floor_y + 82, stage_width, 2), Color("#38364c"))
	for x in range(0, stage_width, 62):
		draw_rect(Rect2(x, floor_y + 16, 2, 66), Color("#23263a"))
		draw_rect(Rect2(x + 6, floor_y + 44, 6, 2), Color("#4b485d"))
		draw_rect(Rect2(x + 51, floor_y + 74, 6, 2), Color("#4b485d"))
		if x % 124 == 0:
			draw_rect(Rect2(x + 22, floor_y + 22, 18, 4), Color("#4d707a"))
