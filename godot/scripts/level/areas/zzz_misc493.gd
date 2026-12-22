extends RefCounted
## misc493: late file (dev probe only). `--near493=x,y,z[,r]`: what is around a point (misc493/near493_probe.gd).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--near493="):
			var n := Node.new(); n.set_script(load("res://scripts/level/misc493/near493_probe.gd")); n.name = "Near493"; L.add_child(n)
	if OS.get_cmdline_user_args().has("--wash493-check"):
		var w := Node.new(); w.set_script(load("res://scripts/level/misc493/wash493_check.gd")); w.name = "Wash493Check"; L.add_child(w)
