extends RefCounted
## w652: late file (after life43 and life498). Small habits for the people at life43's spots
## (scripts/level/w652/w652.gd). `--no-w652` = off. PC only.
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--w652-shots="):
			var s := Node.new(); s.set_script(load("res://scripts/level/w652/tools/w652_shots.gd")); s.name = "W652Shots"; L.add_child.call_deferred(s)
	var W: GDScript = load("res://scripts/level/w652/w652.gd")
	if not W.ON or W.Device.tier() != "pc": return
	var n := Node.new(); n.set_script(W); n.name = "W652"; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--w652-test"):
			var t := Node.new(); t.set_script(load("res://scripts/level/w652/w652_test.gd")); t.name = "W652Test"; L.add_child.call_deferred(t); break
