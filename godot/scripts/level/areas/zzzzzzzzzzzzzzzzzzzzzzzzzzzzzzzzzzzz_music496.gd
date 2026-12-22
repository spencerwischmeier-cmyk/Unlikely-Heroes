extends RefCounted
## music496: late file. The music around the 12-21 story and fight moments (scripts/level/music496/). `--no-music496` = off.
static func build(L) -> void:
	var M := preload("res://scripts/level/music496/music496.gd")
	if M.usable(): var n: Node = M.new(); n.name = "Music496"; L.add_child(n)
