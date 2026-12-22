extends RefCounted
## anim505: hidden townsfolk stop animating (scripts/level/anim505/anim505.gd). `--no-anim505` skips it.
const A := preload("res://scripts/level/anim505/anim505.gd")
static func build(L) -> void:
	var n: Node = null
	if A.ON:
		n = A.new(); n.name = "Anim505"; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a == "--anim505-ab" or a.begins_with("--anim505-dump="):
			var d = load("res://scripts/level/anim505/anim505_dev.gd").new(); d.name = "Anim505Dev"; d.main505 = n; L.add_child(d); break
