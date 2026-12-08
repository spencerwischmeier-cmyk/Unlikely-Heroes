extends RefCounted
## trav153: late file. `--no-trav153` = off. Swing-shot reliability and grind-rail fixes (scripts/level/trav153/trav153.gd).
## Tests: `--trav153-rail-audit` (prints every rail), `--trav153-rail-test` (rides each real rail end to end),
## `--trav153-swing-test` (tries every hook from typical approaches).
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--no-trav153"):
		var d: Node = load("res://scripts/level/trav153/trav153.gd").new(); d.name = "Trav153"
		L.add_child(d)
	if args.has("--trav153-rail-audit") or args.has("--trav153-rail-test") or args.has("--trav153-swing-test"):
		var t: Node = load("res://scripts/level/trav153/trav153_test.gd").new(); t.name = "Trav153Test"
		L.add_child(t)
	for a in args:
		if a.begins_with("--trav153-shots="):
			var sh: Node = load("res://scripts/level/trav153/trav153_shots.gd").new(); sh.name = "Trav153Shots"; sh.prefix = a.substr(16)
			L.add_child(sh)
