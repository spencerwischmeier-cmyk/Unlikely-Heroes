extends RefCounted
## swing232: late file. `--no-swing232` = off. Swing-shot re-measure and fixes (scripts/level/swing232/).
## Dev: `--swing232-probe` fires every hook from foot / run / jump / dash / rail spots and logs hit or miss and why.
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--swing232-probe"):   # (runs with or without --no-swing232, so before/after can be measured)
		var t: Node = load("res://scripts/level/swing232/swing232_probe.gd").new(); t.name = "Swing232Probe"
		L.add_child(t)
	for a in args:
		if a.begins_with("--swing232-shots="):
			var sh: Node = load("res://scripts/level/swing232/swing232_shots.gd").new(); sh.name = "Swing232Shots"; sh.prefix = a.substr(17)
			L.add_child(sh)
	if args.has("--no-swing232"): return
