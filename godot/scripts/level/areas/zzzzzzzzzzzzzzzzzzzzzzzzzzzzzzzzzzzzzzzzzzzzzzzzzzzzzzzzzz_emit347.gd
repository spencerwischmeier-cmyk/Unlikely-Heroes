extends RefCounted
## emit347: late file. World sounds come from where they should (level/emit347/; `--no-emit347` off).
## `--emit347-audit=<dir>/<tag>` adds the dev audit (emit347_audit.gd).

static func build(L) -> void:
	var args := Array(OS.get_cmdline_user_args())
	if args.any(func(a): return String(a).begins_with("--emit347-audit=")):
		var g: Node = load("res://scripts/level/emit347/emit347_audit.gd").new(); g.name = "Emit347Audit"; L.add_child(g)
	if args.has("--no-emit347"): return
	var n: Node = load("res://scripts/level/emit347/emit347.gd").new(); n.name = "Emit347"; L.add_child(n)
