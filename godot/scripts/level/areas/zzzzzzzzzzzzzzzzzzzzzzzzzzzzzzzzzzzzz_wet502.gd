extends RefCounted
## wet502: late file. Puddles and oil patches drawn as water on PC (scripts/level/wet502/wet502.gd). `--no-wet502` = off.
## `--wet502-shots=<dir>` = stills (dev).
static func build(L) -> void:
	var X := preload("res://scripts/level/wet502/wet502.gd")
	if X.ON and not X.Device.lite():
		var n := Node.new(); n.set_script(X); n.name = "Wet502"; L.add_child(n)
	const G662 := preload("res://scripts/level/g662/g662.gd")
	if G662.active():
		var g := G662.new(); g.name = "G662"; L.add_child(g)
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
		elif a.begins_with("--g662-scan="):
			var v := Node.new(); v.set_script(load("res://scripts/level/g662/g662_scan.gd")); v.name = "G662Scan"
			v.set("dir", a.substr(12)); L.add_child(v)
		elif a.begins_with("--g662-cut="):
			var y := Node.new(); y.set_script(load("res://scripts/level/g662/g662_cut.gd")); y.name = "G662Cut"
			y.set("dir", a.substr(11)); L.add_child(y)
		elif a.begins_with("--g704-cut="):
			var z := Node.new(); z.set_script(load("res://scripts/level/g662/g704_cut.gd")); z.name = "G704Cut"
			z.set("dir", a.substr(11)); L.add_child(z)
