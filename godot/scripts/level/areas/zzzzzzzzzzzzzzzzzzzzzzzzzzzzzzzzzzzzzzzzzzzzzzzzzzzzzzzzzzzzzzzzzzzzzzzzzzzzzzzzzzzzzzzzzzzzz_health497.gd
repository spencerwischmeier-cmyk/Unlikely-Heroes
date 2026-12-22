extends RefCounted
## health497: late file. Dev only: `--monkey497[=<min>]` adds the random-input free-roam driver (health497/monkey497.gd).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--monkey497") and not a.begins_with("--monkey497-seed"):
			var n := Node.new(); n.set_script(load("res://scripts/level/health497/monkey497.gd")); n.name = "Monkey497"; L.add_child(n)
			break
