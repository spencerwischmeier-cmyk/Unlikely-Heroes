extends RefCounted
## open495: pacing and guidance in the first five minutes (scripts/level/open495/). Late file (zzz_): after the zones' own polish.
static func build(L) -> void:
	var O := preload("res://scripts/level/open495/open495.gd")
	if not O.on(): return
	O.zones(L.zones)
	var n: Node = load("res://scripts/level/open495/open495_live.gd").new(); n.name = "Open495Live"
	L.add_child(n)
