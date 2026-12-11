extends RefCounted
## splash218: late file. The plaza fountain pool splashes for Vesk, shots and bots (scripts/level/splash218/splash218.gd). `--no-splash218` = off.
const S218 := preload("res://scripts/level/splash218/splash218.gd")

static func build(L) -> void:
	if not S218.on(): return
	var R: Node = S218.new(); L.add_child(R)
