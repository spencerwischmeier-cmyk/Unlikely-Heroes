extends RefCounted
## snag320: late file. Vesk never snags while running (scripts/level/snag320/, `--no-snag320`);
## `--snag320-log[=out]` adds the snag logger, `--snag320-walk` the route runner (dev).
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--no-snag320"):
		var lv: Node = load("res://scripts/level/snag320/snag320_live.gd").new(); lv.name = "Snag320Live"
		L.add_child(lv)
	for a in args:
		if a.begins_with("--snag320-log"):
			var n: Node = load("res://scripts/level/snag320/snag320_log.gd").new(); n.name = "Snag320Log"
			L.add_child(n)
			break
	if args.has("--snag320-walk"):
		var w: Node = load("res://scripts/level/snag320/snag320_walk.gd").new(); w.name = "Snag320Walk"
		L.add_child(w)
	for a in args:
		if a.begins_with("--snag320-probe="):
			var pr: Node = load("res://scripts/level/snag320/snag320_probe.gd").new(); pr.name = "Snag320Probe"
			L.add_child(pr)
			break
