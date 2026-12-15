extends RefCounted
## shake430: camera shake budget (scripts/level/shake430/shake430.gd). `--no-shake430` turns it off;
## `--shake430-log=<tsv>` adds the logger (shake430_log.gd).

static func build(L) -> void:
	var S430 = preload("res://scripts/level/shake430/shake430.gd")
	if S430.ON:   # a shake winds down while the play camera is held (set pieces), instead of landing late
		var late = S430.Late.new(); late.name = "Shake430Late"; late.cam = Game.cam
		late.process_physics_priority = 1000
		L.add_child(late)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shake430-log="):
			var lg: Node = preload("res://scripts/level/shake430/shake430_log.gd").new(); lg.name = "Shake430Log"; L.add_child(lg)
			preload("res://scripts/level/shake430/shake430.gd").log_on = true
			break
