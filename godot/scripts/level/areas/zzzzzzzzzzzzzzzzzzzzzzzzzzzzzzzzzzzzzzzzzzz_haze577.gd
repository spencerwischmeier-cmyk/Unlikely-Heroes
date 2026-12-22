extends RefCounted
## haze577: late file. Big mist, steam, dust and smoke puffs melt into floors and walls instead of ending in a line, on PC
## (scripts/level/haze577/haze577.gd). `--no-haze577` = off.
static func build(L) -> void:
	var X := preload("res://scripts/level/haze577/haze577.gd")
	if X.on(): X.watch(L)
