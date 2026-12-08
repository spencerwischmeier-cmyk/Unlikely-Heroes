extends RefCounted
## walk154: late file. `--no-walk154` = off. Colliders for props that look standable (scripts/level/walk154/walk154.gd). Dev: `--walk154-audit=<file>`, `--walk154-test`.
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--no-walk154"):
		var d: Node = load("res://scripts/level/walk154/walk154.gd").new(); d.name = "Walk154"
		L.add_child(d)
	for a in args:
		if a.begins_with("--walk154-audit=") or a.begins_with("--walk154-views=") or a.begins_with("--walk154-probe=") or a.begins_with("--walk154-info="):
			var t: Node = load("res://scripts/level/walk154/walk154_audit.gd").new(); t.name = "Walk154Audit"; L.add_child(t)
	if args.has("--walk154-test"):
		var t2: Node = load("res://scripts/level/walk154/walk154_test.gd").new(); t2.name = "Walk154Test"; L.add_child(t2)
