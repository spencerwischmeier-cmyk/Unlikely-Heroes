extends RefCounted
## sway301: script-driven movers no longer pass through still scenery (scripts/level/sway301/). Late file.
## `--no-sway301` leaves the fixes out.
static func build(L) -> void:
	const S := preload("res://scripts/level/sway301/sway301.gd")
	if S.on(): S.build(L)
