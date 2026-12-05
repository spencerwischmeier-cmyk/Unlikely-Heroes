extends RefCounted
## gentle38: Skyharbor's difficulty curve (level 1 of 15, the gentle start). Read by scripts/level/difficulty_curve.gd
## (row keys and flags documented there). Later levels add their own curves/<level>.gd with a higher scalar.
const CURVE := {
	scalar = 1.0,
	base = {},
	zones = {},
}
