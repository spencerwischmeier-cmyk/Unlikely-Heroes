extends RefCounted
## w653: late file (after life77, life495 and w652). The townsfolk's relief and cheers once the Crane Bot is beaten
## (scripts/level/w653/w653.gd). `--no-w653` = off. PC only.
static func build(L) -> void:
	var W: GDScript = load("res://scripts/level/w653/w653.gd")
	if not W.ON or W.Device.tier() != "pc": return
	var n := Node.new(); n.set_script(W); n.name = "W653"; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--w653-test"):
			var t := Node.new(); t.set_script(load("res://scripts/level/w653/w653_test.gd")); t.name = "W653Test"; L.add_child.call_deferred(t); break
