extends RefCounted
## life144: calm motion for existing cloth, planting and banners that stood frozen (scripts/level/life144/life144.gd).
## `--no-life144` leaves it out.
const M := preload("res://scripts/level/life144/life144.gd")

static func build(L) -> void:
	if not M.on(): return
	var n: Node = M.new(); n.name = "Life144"; n.L = L
	L.add_child(n)
