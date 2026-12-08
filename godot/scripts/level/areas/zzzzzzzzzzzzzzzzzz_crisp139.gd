extends RefCounted
## crisp139: sharper image on PC (late file). Live part in scripts/level/crisp139/crisp139.gd. `--no-crisp139` leaves it out.
const Crisp := preload("res://scripts/level/crisp139/crisp139.gd")

static func build(L) -> void:
	Crisp.install(L)
