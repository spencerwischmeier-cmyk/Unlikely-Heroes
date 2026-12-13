extends RefCounted
## windsnd365: late file. Adds the wind sound pass (scripts/level/windsnd365/windsnd365.gd; PC only) and, with
## --windsnd365-probe, its logger (windsnd365_probe.gd).
static func build(L) -> void:
	var W := preload("res://scripts/level/windsnd365/windsnd365.gd")
	if W.usable():
		var n := Node.new(); n.set_script(W); n.name = "Windsnd365"; n.set("L", L); L.add_child(n)
	for x in OS.get_cmdline_user_args():
		if x.begins_with("--windsnd365-probe"):
			var p := Node.new(); p.set_script(preload("res://scripts/level/windsnd365/windsnd365_probe.gd")); p.name = "Windsnd365Probe"; L.add_child(p)
			break
