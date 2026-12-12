extends RefCounted
## input292: late file. `--input292-probe[=out]` adds the scripted-press probe (scripts/level/input292/input292_probe.gd).
static func build(L) -> void:
	var n := Node.new(); n.set_script(load("res://scripts/level/input292/input292.gd")); n.name = "Input292"; L.add_child(n)   # the press latch
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--input292-probe"):
			var g := Node.new(); g.set_script(load("res://scripts/level/input292/input292_probe.gd")); g.name = "Input292Probe"
			L.add_child(g)
			break
