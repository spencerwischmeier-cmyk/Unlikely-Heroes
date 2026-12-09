extends RefCounted
## voice176: late file. The voice budget itself lives in scripts/level/voice176/voice176.gd (hooked from snd.gd, teach.gd and the
## world-voice sources); this only adds the dev tools. `--no-voice176` = off. `--voice176-log` prints every decision,
## `--voice176-walk=<secs>` runs a plaza walk and prints lines per minute (add `--voice176-fight` to stand still and let a fight run).
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--voice176-mabbet"):
		var m: Node = load("res://scripts/level/voice176/voice176_mabbet.gd").new(); m.name = "Voice176Mabbet"; L.add_child(m)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--voice176-walk="):
			var w: Node = load("res://scripts/level/voice176/voice176_walk.gd").new(); w.name = "Voice176Walk"; L.add_child(w)
