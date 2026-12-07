extends RefCounted
## clean106: crisp/clean sweep (late file). Live parts in scripts/level/clean106/clean106_z.gd.
##   --no-clean106     leave out the z-fight nudge pass (and the shimmer fixes that check Clean.on())
##   --clean106-scan   print the coplanar pairs the pass finds, then quit
const Z := preload("res://scripts/level/clean106/clean106_z.gd")

static func build(L) -> void:
	Z.install(L)
