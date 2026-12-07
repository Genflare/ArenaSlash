class_name Layers
extends RefCounted
## Central definition of physics collision layers (bit values).
## Used by every body/area so the rules stay consistent in one place.

const SIGHT_BLOCKER_BIT := 1 << 7   # layer 8 - opaque cover and closed gates

const WORLD_BIT := 1 << 0          # layer 1 - ground, walls, platforms
const PLAYER_BIT := 1 << 1         # layer 2 - player body
const ENEMY_BIT := 1 << 2          # layer 3 - enemy body
const PLAYER_HITBOX_BIT := 1 << 3  # layer 4 - player's attack (unused as a layer, kept for clarity)
const ENEMY_HURTBOX_BIT := 1 << 4  # layer 5 - the thing the player's slash hits
const PLAYER_HURTBOX_BIT := 1 << 5 # layer 6 - the thing enemy attacks / projectiles hit
const ENEMY_HITBOX_BIT := 1 << 6   # layer 7 - enemy melee swings + projectiles
