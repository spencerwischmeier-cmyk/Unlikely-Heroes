extends RefCounted
## roam495: things to do in free roam after the Crane Bot (scripts/level/roam495/roam495.gd). `--no-roam495` = off.
## Dev: `--roam495-log`, `--roam495-probe[=out]`, `--roam495-shots=<prefix>`.
static func build(L) -> void:
	if preload("res://scripts/level/roam495/roam495.gd").ON:
		var n := Node.new(); n.set_script(load("res://scripts/level/roam495/roam495.gd")); n.name = "Roam495"; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--roam495-probe") or a.begins_with("--roam495-shots="):
			var p := Node.new(); p.set_script(load("res://scripts/level/roam495/roam495_probe.gd")); p.name = "Roam495Probe"; L.add_child(p); break
