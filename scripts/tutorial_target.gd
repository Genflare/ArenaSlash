extends Node2D

signal struck(heavy: bool)

var shielded := false
var flash_time := 0.0

func receive_hit(_from_position: Vector2, heavy: bool) -> void:
	flash_time = 0.13
	var cue := &"enemy_hit"
	if shielded:
		cue = &"shield_break" if heavy else &"shield_absorb"
	CombatAudio.play(cue, global_position)
	struck.emit(heavy)
	queue_redraw()

func _process(delta: float) -> void:
	if flash_time > 0.0:
		flash_time = maxf(flash_time - delta, 0.0)
		queue_redraw()

func _draw() -> void:
	var wood := Color("#77525a")
	var trim := Color("#deb779") if shielded else GameStyle.TEAL
	if flash_time > 0.0:
		trim = GameStyle.PAPER
	draw_rect(Rect2(-18, 22, 36, 6), Color("#243742"))
	draw_rect(Rect2(-3, -10, 6, 34), wood)
	draw_rect(Rect2(-18, -29, 36, 39), GameStyle.INK)
	draw_rect(Rect2(-15, -26, 30, 33), wood)
	draw_rect(Rect2(-12, -22, 24, 25), trim)
	draw_rect(Rect2(-9, -19, 18, 19), Color("#3f5258"))
	draw_rect(Rect2(-3, -13, 6, 7), trim)
	if shielded:
		draw_rect(Rect2(-21, -14, 42, 3), trim)
		draw_rect(Rect2(-21, 0, 42, 3), trim)
