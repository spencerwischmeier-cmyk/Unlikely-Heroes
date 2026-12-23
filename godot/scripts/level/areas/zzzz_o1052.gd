extends RefCounted
## o1052: area and boss music read shortly before it is needed, and let go afterwards (scripts/level/o1052/)
static func build(L) -> void:
	var O := preload("res://scripts/level/o1052/o1052.gd")
	if O.ON:
		var n := Node.new(); n.set_script(O); n.name = "O1052"; L.add_child(n)
