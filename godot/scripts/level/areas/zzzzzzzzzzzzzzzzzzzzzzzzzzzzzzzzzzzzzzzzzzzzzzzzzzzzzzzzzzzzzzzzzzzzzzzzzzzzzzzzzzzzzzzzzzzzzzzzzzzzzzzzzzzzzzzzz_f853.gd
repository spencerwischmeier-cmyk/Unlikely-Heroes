extends RefCounted
## f853: late file. `--f853-test=<edges>` adds the test of jump presses during ledge pulls (level/f853/).

static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--f853-test="):
			var n: Node = load("res://scripts/level/%s_test.gd" % ("f940/f940" if OS.get_cmdline_user_args().has("--f940-pad") or "--f940-test=" in " ".join(OS.get_cmdline_user_args()) else "f853/f853")).new(); n.name = "F853Test"; L.get_tree().root.add_child.call_deferred(n); return
