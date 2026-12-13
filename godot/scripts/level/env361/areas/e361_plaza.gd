extends RefCounted
## env361 plaza: wall and roof dressing for this area (see ../env361.gd). `--no-env361-plaza` leaves it out.
const Walls := preload("res://scripts/level/env361/env361_walls.gd")
const Kit := preload("res://scripts/level/env361/env361_kit.gd")

## [x, floor y, z, normal x, normal z, width, height, style, seed]
const WALLS := [
	[-22.0, 0.0, 24.5, -1, 0, 8.0, 4.4, "shop", 1, Color(0.82, 0.92, 0.9)],       # the Rusty Kettle's west face (the lantern-bridge side)
	[-22.0, 0.0, 41.75, -1, 0, 8.5, 4.4, "shop", 2, Color(0.97, 0.88, 0.78)],     # Gizmart's west face
	[-14.0, 0.0, 46.0, 0, 1, 8.0, 4.4, "shop", 3, Color(0.8, 0.86, 0.95)],        # the Lucky Lug Nut's back
	[21.3, 0.0, 41.0, 1, 0, 8.6, 4.4, "tenement", 4, Color(0.96, 0.92, 0.82)],    # the bank's east face (the freight gangway side)
	[16.0, 0.0, 45.3, 0, 1, 10.6, 4.4, "shop", 5, Color(0.96, 0.92, 0.82)],       # the bank's south face
]

static func build(L, B, host: Node3D) -> void:
	Walls.steam_at(host, Walls.build(B, WALLS))
