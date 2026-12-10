extends RefCounted
## late197: invisible guards on the open edges of the late-zone decks (scripts/level/late197/late197.gd). Late, after
## every railing and edge pass. `--no-late197` turns it off.
const Late197 := preload("res://scripts/level/late197/late197.gd")
static func build(L) -> void:
	if not Late197.on(): return
	var n := Late197.new(); n.name = "Late197"; L.add_child(n)
