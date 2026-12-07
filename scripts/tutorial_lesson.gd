class_name TutorialLesson
extends Resource
## An editable practice objective. Targets use room coordinates, relative to PlayerSpawn.

enum Check { WALK, JUMP, SPRINT, LIGHT_CHAIN, HEAVY_HIT, SPELL_HIT, LEVITATE, BLINK }

@export var title := ""
@export_multiline var instructions := ""
@export var check: Check = Check.WALK
## Pixels for walking, jumping or blinking, and seconds for sprinting or levitating.
@export_range(0.0, 1200.0, 0.01) var amount := 0.0
@export var target_offset := Vector2(82, 0)
