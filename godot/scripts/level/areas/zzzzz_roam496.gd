extends RefCounted
## roam496: something to run again in every area after the Crane Bot (scripts/level/roam496/roam496.gd). `--no-roam496` = off.
## Dev: `--roam496-log`, `--roam496-probe[=out]`, `--roam496-talk[=out]`, `--roam496-shots=<prefix>`.
static func build(L) -> void:
	if preload("res://scripts/level/roam495/roam495.gd").ON and preload("res://scripts/level/roam496/roam496.gd").ON:
		var n := Node.new(); n.set_script(load("res://scripts/level/roam496/roam496.gd")); n.name = "Roam496"; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--roam496-probe") or a.begins_with("--roam496-talk") or a.begins_with("--roam496-shots="):
			var p := Node.new(); p.set_script(load("res://scripts/level/roam496/roam496_probe.gd")); p.name = "Roam496Probe"; L.add_child(p); break
