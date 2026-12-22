extends RefCounted
## citlook497: late file: exact doubles don't stay side by side in free roam (scripts/level/citlook497/). PC only.
static func build(L) -> void:
	var S := preload("res://scripts/level/citlook497/citlook497.gd")
	if S.on(): var n := S.new(); n.name = "Citlook497"; L.add_child(n)
