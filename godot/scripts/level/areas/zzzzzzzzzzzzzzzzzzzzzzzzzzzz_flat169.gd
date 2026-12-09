extends RefCounted
## flat169: late file. `--no-flat169` = off. Fixes flat/black/unlit surfaces from the audit168 look audit (scripts/level/flat169/flat169.gd).
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--no-flat169"):
		var d: Node = load("res://scripts/level/flat169/flat169.gd").new(); d.name = "Flat169"; L.add_child(d)
	for a in args:
		if a.begins_with("--flat169-probe="):
			var t: Node = load("res://scripts/level/flat169/flat169_probe.gd").new(); t.name = "Flat169Probe"; L.add_child(t)
		if a.begins_with("--flat169-scan="):
			var t2: Node = load("res://scripts/level/flat169/flat169_probe2.gd").new(); L.add_child(t2)
