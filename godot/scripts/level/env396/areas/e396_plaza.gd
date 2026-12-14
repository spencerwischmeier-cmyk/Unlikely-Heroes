extends RefCounted
## env396 plaza: the clock tower's bare lower faces (TOWER = (17, 0, 22.5), plaster 5 x 5 m up to the balcony at 4.4 m).
## South and east faces are what you see heading out to the Cargo Docks; the north face is seen from the causeway gate.
## The west face (door and the HARBOR CLOCK sign) is left alone. `--no-env396-plaza` leaves it out.
const Kit := preload("res://scripts/level/env361/env361_kit.gd")
const K6 := preload("res://scripts/level/env396/env396_kit.gd")

static func build(L, B, host: Node3D) -> void:
	var T := Vector3(17, 0, 22.5)
	var trim := Color(0.93, 0.9, 0.82)
	# south face (bunting hangs across it at about 2.9 m, so the windows sit above it and the lamp below)
	var S = Kit.Wall.new(T + Vector3(0, 0, 2.5), Vector3(0, 0, 1), 5.0, 4.4, 396)
	for a in [-1.15, 1.15]:
		Kit.window(B, S, a, 3.72, 0.8, 0.9, a > 0.0, true, false, Color(0, 0, 0, 0), trim)
	Kit.pipe_v(B, S, 1.85, 0.6, 4.3, 0.07, Kit.paint("pipe396", Color(0.33, 0.5, 0.52), 0.5, 0.4))
	Kit.lamp(B, S, -1.95, 2.25)
	# east face (towards the freight gangway)
	var E = Kit.Wall.new(T + Vector3(2.5, 0, 0), Vector3(1, 0, 0), 5.0, 4.4, 397)
	Kit.window(B, E, 0.2, 3.6, 0.9, 1.0, false, true, true, Color(0, 0, 0, 0), trim)
	Kit.vent_box(B, E, -1.45, 1.75, 0.7)
	Kit.pipe_v(B, E, 2.2, 0.6, 4.3, 0.07, Kit.paint("pipe396", Color(0.33, 0.5, 0.52), 0.5, 0.4))
	Kit.cable(B, E, -2.2, 4.15, 1.6, 4.05, 0.18, 6)
	# the alley behind the tower (1.9 m to the balcony posts, off every route): two crates and a bin by the wall
	K6.crate(B, host, E, 1.05, 0.68, 0.62, 0.12)
	K6.crate(B, host, E, 1.05, 0.66, 0.42, -0.2, 0.62)
	K6.bin(B, host, E, -0.35, 0.66)
	# north face (seen from the causeway gate)
	var N = Kit.Wall.new(T + Vector3(0, 0, -2.5), Vector3(0, 0, -1), 5.0, 4.4, 398)
	Kit.window(B, N, -0.9, 3.6, 0.9, 1.0, false, true, true, Color(0, 0, 0, 0), trim)
	Kit.lamp(B, N, 1.2, 2.5)
	Kit.pipe_v(B, N, -2.2, 0.6, 4.3, 0.07, Kit.paint("pipe396", Color(0.33, 0.5, 0.52), 0.5, 0.4))
