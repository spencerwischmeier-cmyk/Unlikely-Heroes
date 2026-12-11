extends RefCounted
## falls192 late file. `--no-falls192` = off. See scripts/level/falls192/falls192.gd.
static func build(L) -> void:
	load("res://scripts/level/falls192/falls192.gd").build(L)
