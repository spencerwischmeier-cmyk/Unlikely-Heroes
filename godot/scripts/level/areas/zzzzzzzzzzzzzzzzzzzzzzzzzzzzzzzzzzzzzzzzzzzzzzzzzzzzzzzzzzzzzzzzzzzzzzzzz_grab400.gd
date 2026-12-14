extends RefCounted
## grab400: laid sprockets are drawn in, one pitch ladder for every sprocket, docks sprockets spark (scripts/level/grab400/grab400.gd).
## `--no-grab400` turns it off; `--grab400-log=<tsv>` adds the logger (grab400_log.gd).

static func build(L) -> void:
	var G := preload("res://scripts/level/grab400/grab400.gd")
	if G.ON:
		var n: Node = G.new(); n.name = "Grab400"; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--grab400-log="):
			var lg: Node = preload("res://scripts/level/grab400/grab400_log.gd").new(); lg.name = "Grab400Log"; L.add_child(lg)
			break
