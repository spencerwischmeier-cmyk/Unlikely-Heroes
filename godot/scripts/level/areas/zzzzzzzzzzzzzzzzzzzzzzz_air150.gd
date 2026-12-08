extends RefCounted
## air150: late file. Wind-borne leaves and petals, extra dust, pier spray and bird flyovers (scripts/level/air150/air150.gd).
## PC tier only; `--no-air150` leaves it out.
const A := preload("res://scripts/level/air150/air150.gd")

static func build(L) -> void:
	if not A.on(): return
	var n: Node3D = A.new(); n.name = "Air150"; n.L = L
	L.add_child(n)
