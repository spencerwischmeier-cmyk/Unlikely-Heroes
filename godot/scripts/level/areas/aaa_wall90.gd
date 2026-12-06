extends RefCounted
## wall90 hook: see level/wall90/wall90.gd (PC close-up grime/relief on Mats.surface walls and rails).
##   --wall90-shots=<prefix>[,only=a,b]  still tour for before/after shots; --no-wall90 for the "before"
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--wall90-shots="):
			var sh: Node = preload("res://scripts/level/wall90/wall90_shots.gd").new(); sh.name = "Wall90Shots"
			L.add_child(sh)
