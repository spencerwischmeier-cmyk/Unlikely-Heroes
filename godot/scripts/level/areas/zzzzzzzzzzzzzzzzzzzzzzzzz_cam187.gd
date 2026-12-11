extends RefCounted
## cam187: late file. `--no-cam187` = off. Adds the lens-cover director (scripts/level/cam187/cam187.gd); `--cam187-probe=<prefix>` adds the dev probe.
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--no-cam187"):
		var d: Node = load("res://scripts/level/cam187/cam187.gd").new(); d.name = "Cam187"
		L.add_child(d)
	for a in args:
		if a.begins_with("--cam187-probe="):
			var t: Node = load("res://scripts/level/cam187/cam187_probe.gd").new(); t.name = "Cam187Probe"
			L.add_child(t)
