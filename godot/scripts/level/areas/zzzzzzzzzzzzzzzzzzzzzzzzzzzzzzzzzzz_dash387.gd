extends RefCounted
## dash387: late file. `--dash387-probe[=out]` adds the dash / air control consistency probe (scripts/level/dash387/dash387_probe.gd).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dash387-probe"):
			var g := Node.new(); g.set_script(load("res://scripts/level/dash387/dash387_probe.gd")); g.name = "Dash387Probe"
			L.add_child(g)
			break
