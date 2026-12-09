extends RefCounted
## arenafloor: the Crane Bot stage floor pass (scripts/level/arenafloor/arenafloor.gd). Late, after the arena look
## passes (y_yard_arena.gd, look52). `--no-arenafloor` turns it off.
const AF := preload("res://scripts/level/arenafloor/arenafloor.gd")

static func build(L) -> void:
	if not L.islands.has("arena") or not AF.on(): return
	AF.build(L)
