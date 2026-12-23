extends RefCounted
## g996 hook: the Crane Yard's girders seen from close by (level/g996/g996.gd, PC only). `--no-g996` = off.
static func build(_L) -> void:
	preload("res://scripts/level/g996/g996.gd").steel()
