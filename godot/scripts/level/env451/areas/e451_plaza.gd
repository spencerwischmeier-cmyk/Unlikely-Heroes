extends RefCounted
## env451 plaza: the Dock Plaza is the first big hub and already full (shops, stalls, bunting, the clock tower); it is also
## a fight floor, so nothing goes on it. Pennants fly from brackets on the free stretches of its outer rim and the park's,
## so the hub's edges show the wind. `--no-env451-plaza` = off.
const R := preload("res://scripts/level/env451/areas/_rim.gd")
static func build(L, B, host: Node3D) -> void:
	R.log_pts("plaza pennant", R.pennants(L, B, host, ["plaza", "plaza_park"], 9.0, 6, 0))
