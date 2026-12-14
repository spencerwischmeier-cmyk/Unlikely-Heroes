extends RefCounted
## env361 terrace: wall and roof dressing for this area (see ../env361.gd). `--no-env361-terrace` leaves it out.
const Walls := preload("res://scripts/level/env361/env361_walls.gd")
const Kit := preload("res://scripts/level/env361/env361_kit.gd")

## [x, floor y, z, normal x, normal z, width, height, style, seed]
const WALLS := [
	[-71.0, 0.0, 19.5, 0, -1, 18.0, 6.0, "tenement", 11, Color(0.97, 0.9, 0.78), 0.2],  # the terrace's north wall (seen from the lantern-bridge side)
]

static func build(L, B, host: Node3D) -> void:
	Walls.steam_at(host, Walls.build(B, WALLS))
