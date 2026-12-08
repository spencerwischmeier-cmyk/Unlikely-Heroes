extends RefCounted
## crisp141: material outlier tune on PC (late file). Live part in scripts/level/crisp141/crisp141.gd. `--no-crisp141` leaves it out.
const Crisp := preload("res://scripts/level/crisp141/crisp141.gd")

static func build(L) -> void:
	Crisp.install(L)
