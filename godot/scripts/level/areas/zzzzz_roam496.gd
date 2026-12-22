extends RefCounted
## roam496: something to run again in every area after the Crane Bot (scripts/level/roam496/roam496.gd). `--no-roam496` = off.
## Dev: `--roam496-log`, `--roam496-probe[=out]`, `--roam496-talk[=out]`, `--roam496-shots=<prefix>`.
static func build(L) -> void:
	if preload("res://scripts/level/roam495/roam495.gd").ON and preload("res://scripts/level/roam496/roam496.gd").ON:
		var n := Node.new(); n.set_script(load("res://scripts/level/roam496/roam496.gd")); n.name = "Roam496"; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--roam496-probe") or a.begins_with("--roam496-talk") or a.begins_with("--roam496-shots="):
			var p := Node.new(); p.set_script(load("res://scripts/level/roam496/roam496_probe.gd")); p.name = "Roam496Probe"; L.add_child(p); break
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--roam498-probe"):
			var p8 := Node.new(); p8.set_script(load("res://scripts/level/roam496/roam498_probe.gd")); p8.name = "Roam498Probe"; L.add_child(p8); break
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--roam499-probe"):
			var p9 := Node.new(); p9.set_script(load("res://scripts/level/roam496/roam499_probe.gd")); p9.name = "Roam499Probe"; L.add_child(p9); break
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--roam497-probe="):     # it lives through Quit to Title, so it hangs on the root, once
			var root: Window = Game.get_tree().root
			if root.has_node("Roam497Probe"): break
			var q := Node.new(); q.set_script(load("res://scripts/level/roam496/roam497_probe.gd")); q.name = "Roam497Probe"; root.add_child.call_deferred(q); break
