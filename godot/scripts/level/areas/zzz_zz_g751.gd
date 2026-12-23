extends RefCounted
## g751: the far view's outlines from the Crane Bot fight (scripts/level/g751/).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--g751-dump="): L.add_child(load("res://scripts/level/g751/g751_dump.gd").new())
	var G := preload("res://scripts/level/g751/g751.gd")
	if G.ON:
		var n: Node3D = G.new(); n.name = "G751"; n.L = L; L.add_child(n)
