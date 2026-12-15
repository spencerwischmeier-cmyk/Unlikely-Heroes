extends RefCounted
## env361 yard: wall and roof dressing for this area (see ../env361.gd). `--no-env361-yard` leaves it out.
const Walls := preload("res://scripts/level/env361/env361_walls.gd")
const Kit := preload("res://scripts/level/env361/env361_kit.gd")

## [x, floor y, z, normal x, normal z, width, height, style, seed]
const WALLS := [
]

static func build(L, B, host: Node3D) -> void:
	Walls.edges(L, B, ["yard_row", "yard_pen", "yard_gate", "yard_foundry"], "yard", 28)
	Walls.steam_at(host, Walls.build(B, WALLS))
