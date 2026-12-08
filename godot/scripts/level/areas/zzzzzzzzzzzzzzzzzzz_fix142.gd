extends RefCounted
## fix142 (beta pass 26): the camera fixes in scripts/level/fix142/fix142.gd. Late file. `--no-fix142` leaves it out.
const F := preload("res://scripts/level/fix142/fix142.gd")

static func build(L) -> void:
	if not F.on(): return
	var d: Node = F.new(); d.name = "Fix142"
	L.add_child(d)
