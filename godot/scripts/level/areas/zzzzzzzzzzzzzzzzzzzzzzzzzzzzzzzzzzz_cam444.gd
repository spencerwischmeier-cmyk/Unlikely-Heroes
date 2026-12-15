extends RefCounted
## cam444: scenery across the fight lens at the mast and the Yard Gate (level/cam444/cam444.gd, `--no-cam444` = off;
## `--cam444-units` prints what it adds); `--cam444-log=<tsv>` adds the lens logger (cam444_log.gd).

static func build(L) -> void:
	var C := preload("res://scripts/level/cam444/cam444.gd")
	if C.ON:
		var d: Node = C.new(); d.name = "Cam444"
		L.add_child(d)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cam444-log="):
			var g := Node.new(); g.set_script(load("res://scripts/level/cam444/cam444_log.gd")); g.name = "Cam444Log"
			L.add_child(g)
