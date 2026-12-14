extends RefCounted
## env361 docks: wall and roof dressing for this area (see ../env361.gd). `--no-env361-docks` leaves it out.
const Walls := preload("res://scripts/level/env361/env361_walls.gd")
const Kit := preload("res://scripts/level/env361/env361_kit.gd")

## [x, floor y, z, normal x, normal z, width, height, style, seed]
const WALLS := [
	[127.5, 0.0, 14.0, 0, -1, 28.0, 9.3, "works", 31],
	[127.5, 0.0, 46.0, 0, 1, 28.0, 9.3, "works", 32],
	[142.0, 0.0, 20.5, 1, 0, 14.0, 9.3, "works", 33],
	[142.0, 0.0, 39.5, 1, 0, 12.0, 9.3, "works", 34],
]

static func build(L, B, host: Node3D) -> void:
	Walls.steam_at(host, Walls.build(B, WALLS))
