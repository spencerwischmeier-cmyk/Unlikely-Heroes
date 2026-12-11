extends RefCounted
## cam269: late file. `--no-cam269` = off. The fight camera's near-lens fixes (scripts/level/cam269/cam269.gd); `--cam269-probe[=<secs>]` adds the dev probe.
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--no-cam269"):
		var d: Node = load("res://scripts/level/cam269/cam269.gd").new(); d.name = "Cam269"
		L.add_child(d)
	for a in args:
		if a.begins_with("--cam269-shots="):
			var sh: Node = load("res://scripts/level/cam269/cam269_shots.gd").new(); sh.name = "Cam269Shots"
			L.add_child(sh)
		if a == "--cam269-probe" or a.begins_with("--cam269-probe="):
			var t: Node = load("res://scripts/level/cam269/cam269_probe.gd").new(); t.name = "Cam269Probe"
			L.add_child(t)
