extends RefCounted
## teach415: each new move or enemy is shown before it's demanded (scripts/level/teach415/teach415.gd).
## `--no-teach415` turns the fixes off; `--teach415-log=<tsv>` adds the logger (teach415_log.gd).

static func build(L) -> void:
	var C = preload("res://scripts/level/teach415/teach415.gd")
	if C.ON:
		var n: Node = C.new(); n.name = "Teach415"; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--teach415-log="):
			var lg: Node = preload("res://scripts/level/teach415/teach415_log.gd").new(); lg.name = "Teach415Log"; L.add_child(lg)
			break
