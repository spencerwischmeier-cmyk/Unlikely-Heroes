extends RefCounted
## return234: late file. Life comes back to a freed zone over a minute (scripts/level/return234/return234.gd). `--no-return234`
## leaves it out (liberation.gd then does its old quick return); `--return234-test` / `--return234-shots=<prefix>` add the check.
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--no-return234"):      # (the check below still comes up without it, and fails: t787)
		var d: Node = load("res://scripts/level/return234/return234.gd").new(); d.name = "Return234"
		L.add_child(d)
	for a in args:
		if a == "--return234-test" or a.begins_with("--return234-shots="):
			var t: Node = load("res://scripts/level/return234/return234_test.gd").new(); t.name = "Return234Test"
			L.add_child(t); break
