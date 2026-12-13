extends RefCounted
## water351: late file. Adds the water node (scripts/level/water351/water351.gd) unless `--no-water351`;
## `--water351-probe[=out]` adds the audit probe (water351_probe.gd), `--water351-test` the headless check.
static func build(L) -> void:
	var W := preload("res://scripts/level/water351/water351.gd")
	if W.ON:
		var n := Node.new(); n.set_script(W); n.name = "Water351"; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--water351-probe"):
			var g := Node.new(); g.set_script(load("res://scripts/level/water351/water351_probe.gd")); g.name = "Water351Probe"
			g.set("out", a.substr(17) if a.length() > 17 else ""); L.add_child(g)
		elif a.begins_with("--water351-shots="):
			var h := Node.new(); h.set_script(load("res://scripts/level/water351/water351_shots.gd")); h.name = "Water351Shots"
			h.set("dir", a.substr(17)); L.add_child(h)
		elif a == "--water351-test":
			var t := Node.new(); t.set_script(load("res://scripts/level/water351/water351_test.gd")); t.name = "Water351Test"; L.add_child(t)
