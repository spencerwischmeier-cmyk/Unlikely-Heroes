extends RefCounted
## farlife360: late file. The panic crowd keeps moving naturally at every distance (level/farlife360/; `--no-farlife360` off).

static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--farlife360-why="):
			var w: Node = load("res://scripts/level/farlife360/farlife360_why.gd").new(); w.name = "FarLife360Why"; L.add_child(w)
	if OS.get_cmdline_user_args().has("--no-farlife360"): return
	var p := "res://scripts/level/farlife360/farlife360.gd"
	if ResourceLoader.exists(p):
		var n: Node = load(p).new(); n.name = "FarLife360"; L.add_child(n)
