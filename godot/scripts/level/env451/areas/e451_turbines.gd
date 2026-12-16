extends RefCounted
## env451 turbines: the dock wind turbines on Pier B and Pier C (Pier A's is on the fight floor and left alone): long wind
## streaks racing through past the rotors, and a cup anemometer on a rim bracket of each pier (kept off env422's
## windsocks and standpipe). `--no-env451-turbines` = off.
const R := preload("res://scripts/level/env451/areas/_rim.gd")
const Air := preload("res://scripts/level/env451/env451_air.gd")
## the turbines (final coordinates: level_skyharbor's docks moved by the spread, x + 30): base
const TURBINES := [Vector3(93, 4, -3), Vector3(103, 6, -43)]
static func build(L, B, host: Node3D) -> void:
	var avoid: Array = []
	for n in (L as Node).find_children("E422_*", "Node3D", true, false): avoid.append((n as Node3D).global_position)
	var an: Array = []
	for nm in ["pier_b", "pier_c"]:
		an.append_array(R.anemometers(L, B, host, [nm], 1, avoid + an))
	R.log_pts("turbines anemometer", an)
	var i := 20
	for t in TURBINES:
		host.add_child(Air.streaks(t + Vector3(0, 6.0, 0), i, 16.0, 6.0)); i += 1
