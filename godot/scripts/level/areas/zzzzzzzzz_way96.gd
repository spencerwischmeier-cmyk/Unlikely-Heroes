extends RefCounted
## way96: late file. `--wayfind-spot=<goal_id>` dev tool (scripts/level/way96/way96_spot.gd); `--no-way96` leaves it out.
const Spot := preload("res://scripts/level/way96/way96_spot.gd")

static func build(L) -> void:
	var id: String = Spot.wanted()
	if id == "": return
	var n: Node = Spot.new(); n.name = "Way96Spot"; n.id = id
	L.add_child(n)
