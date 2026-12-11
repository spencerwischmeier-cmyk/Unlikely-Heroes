extends RefCounted
## vend227: late file. Market vendors at work (scripts/level/vend227/vend227.gd). `--no-vend227` leaves it out;
## `--vend227-test` / `--vend227-shots=<prefix>` add the check (vend227_test.gd).
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--no-vend227"):
		var d: Node = load("res://scripts/level/vend227/vend227.gd").new(); d.name = "Vend227"
		L.add_child(d)
	for a in args:
		if a == "--vend227-test" or a.begins_with("--vend227-shots="):
			var t: Node = load("res://scripts/level/vend227/vend227_test.gd").new(); t.name = "Vend227Test"
			L.add_child(t); break
