extends RefCounted
## life147: hanging things sway in the calm wind (scripts/level/life147/life147.gd). `--no-life147` leaves it out; PC tier only.
const M := preload("res://scripts/level/life147/life147.gd")

static func build(L) -> void:
	if not M.on(): return
	var n: Node = M.new(); n.name = "Life147"; n.L = L
	L.add_child(n)
