extends RefCounted
## env396 docks: Depot 7's west facade (face x = 114.0, pilasters every 4 m standing 0.25 m proud, bay doors at z 17.8..23.2
## and 36.8..42.2, the DEPOT 7 letters at z ~27..33 / y ~6.7..7.9, BAY signs at y 5.8 above the doors). Everything here is
## wall-hung and mostly above the container stacks (Spencer's Depot bays clutter: nothing is added on the floor).
## `--no-env396-docks` leaves it out.
const Kit := preload("res://scripts/level/env361/env361_kit.gd")
const K6 := preload("res://scripts/level/env396/env396_kit.gd")
const Walls := preload("res://scripts/level/env361/env361_walls.gd")

static func build(L, B, host: Node3D) -> void:
	var n := Vector3(-1, 0, 0)
	var W = Kit.Wall.new(Vector3(114.0, 0, 30), n, 32.0, 9.0, 961)        # a = z - 30
	var P = Kit.Wall.new(Vector3(113.75, 0, 30), n, 32.0, 9.0, 962)       # the pilaster plane, for runs that cross them
	# a conduit under the eaves along the whole facade, over the letters
	Kit.conduit(B, P, 8.55, -15.4, 15.4)
	# the two clear panels (z 24..28 and 32..36): a clerestory window, a louvred vent, a drain pipe down the panel edge
	for a in [-4.0, 4.0]:
		K6.clerestory(B, W, a + (-0.35 if a < 0.0 else 0.35), 7.35, 1.3, 1.0)
		Kit.vent_box(B, W, a, 4.9, 0.85, a > 0.0)
	Kit.pipe_v(B, W, -5.5, 0.0, 8.4, 0.08, Kit.paint("pipe396d", Color(0.32, 0.36, 0.4), 0.5, 0.5))
	Kit.pipe_v(B, W, 5.5, 0.0, 8.4, 0.08, Kit.paint("pipe396d", Color(0.32, 0.36, 0.4), 0.5, 0.5))
	Walls.steam_at(host, W.steam)
