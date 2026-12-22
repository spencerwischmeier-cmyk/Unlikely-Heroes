extends RefCounted
## wet502: late file. Puddles and oil patches drawn as water on PC (scripts/level/wet502/wet502.gd). `--no-wet502` = off.
## `--wet502-shots=<dir>` = stills (dev).
static func build(L) -> void:
	var X := preload("res://scripts/level/wet502/wet502.gd")
	if X.ON and not X.Device.lite():
		var n := Node.new(); n.set_script(X); n.name = "Wet502"; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--wet502-shots="):
			var h := Node.new(); h.set_script(load("res://scripts/level/wet502/wet502_shots.gd")); h.name = "Wet502Shots"
			h.set("dir", a.substr(15)); L.add_child(h)
		elif a.begins_with("--g646-shots="):
			var g := Node.new(); g.set_script(load("res://scripts/level/g646/g646_shots.gd")); g.name = "G646Shots"
			g.set("dir", a.substr(13)); L.add_child(g)
		elif a.begins_with("--g654-probe="):
			var q := Node.new(); q.set_script(load("res://scripts/level/g654/g654_probe.gd")); q.name = "G654Probe"
			q.set("dir", a.substr(13)); L.add_child(q)
