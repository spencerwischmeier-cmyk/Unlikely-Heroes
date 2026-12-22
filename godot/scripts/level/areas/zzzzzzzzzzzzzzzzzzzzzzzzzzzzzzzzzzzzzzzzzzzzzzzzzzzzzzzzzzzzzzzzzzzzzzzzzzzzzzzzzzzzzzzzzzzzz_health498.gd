extends RefCounted
## health498: late file. Dev only: `--health498-shots=<dir>` adds the phone HUD still tool (health498/health498_shots.gd).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--health498-shots="):
			var n := Node.new(); n.set_script(load("res://scripts/level/health498/health498_shots.gd")); n.name = "Health498Shots"; L.add_child(n)
			break
