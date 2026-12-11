extends RefCounted
## debris236: late file. Fight leftovers settle, fade and get tidied (scripts/level/debris236/debris236.gd). `--no-debris236` leaves
## it out; `--debris236-probe` adds the dev probe (debris236_probe.gd), `--debris236-test` the check (debris236_test.gd).
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--no-debris236") and ResourceLoader.exists("res://scripts/level/debris236/debris236.gd"):
		var d: Node = load("res://scripts/level/debris236/debris236.gd").new(); d.name = "Debris236"
		L.add_child(d)
	var shots := false
	for a in args: if a.begins_with("--debris236-shots="): shots = true
	if args.has("--debris236-test") or shots:
		var t: Node = load("res://scripts/level/debris236/debris236_test.gd").new(); t.name = "Debris236Test"
		L.add_child(t)
	if args.has("--debris236-probe"):
		var p: Node = load("res://scripts/level/debris236/debris236_probe.gd").new(); p.name = "Debris236Probe"
		L.add_child(p)
