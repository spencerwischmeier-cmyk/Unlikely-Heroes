extends RefCounted
## env451 gate: the Yard Gate approach (the lift-bridge and its south landing, the gate deck): steam breathing up past the
## free rims from the yard's vents (the Crane Yard's own steam, env402, stops at the Row), and pennants on the rim
## brackets, clear of the gate frames and their signs. `--no-env451-gate` = off.
const R := preload("res://scripts/level/env451/areas/_rim.gd")
const NAMES := ["yard_liftbridge_s", "yard_liftbridge", "yard_gate"]
static func build(L, B, host: Node3D) -> void:
	var pn: Array = R.pennants(L, B, host, NAMES, 8.0, 4, 2)
	R.log_pts("gate pennant", pn)
	R.log_pts("gate plume", R.plumes(L, host, NAMES, 12.0, 3, 10, pn))
