extends RefCounted
## env451 row: Container Row is a fight floor and already has env402's steam plumes on its rims; this adds only pennants
## on the free outer rim brackets, kept off the plumes. `--no-env451-row` = off.
const R := preload("res://scripts/level/env451/areas/_rim.gd")
static func build(L, B, host: Node3D) -> void:
	var avoid: Array = []
	for n in (L as Node).find_children("E402_near_plume_*", "CPUParticles3D", true, false): avoid.append((n as Node3D).global_position)
	R.log_pts("row pennant", R.pennants(L, B, host, ["yard_row"], 10.0, 4, 3, avoid))
