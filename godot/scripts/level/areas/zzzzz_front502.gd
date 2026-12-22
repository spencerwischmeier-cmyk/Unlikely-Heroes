extends RefCounted
## front502: glass, frames and rooms on the plaza's shop windows and doors (scripts/level/front502/, `--no-front502`),
## and front503: the same for the windows built into models (`--no-front503`)
static func build(L) -> void:
	preload("res://scripts/level/front502/front502.gd").build(L)
	preload("res://scripts/level/front502/front503.gd").build(L)
