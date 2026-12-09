extends RefCounted
## walk162: late file. `--no-walk162` = off. Fall-cluster fixes from beta pass 32 (scripts/level/walk162/walk162.gd) and a clean off-world sign board.
## Dev: `--walk162-test`, `--walk162-probe=x,y,z;...`.
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--no-walk162"):
		var d: Node = load("res://scripts/level/walk162/walk162.gd").new(); d.name = "Walk162"
		L.add_child(d)
	if args.has("--walk162-test"):
		var t: Node = load("res://scripts/level/walk162/walk162_test.gd").new(); t.name = "Walk162Test"; L.add_child(t)
	if args.has("--walk162-trail"):
		var tr: Node = load("res://scripts/level/walk162/walk162_trail.gd").new(); L.add_child(tr)
	for a in args:
		if a.begins_with("--walk162-probe="):
			var p: Node = load("res://scripts/level/walk162/walk162_probe.gd").new(); p.set("spec", a.substr(16)); L.add_child(p)
		if a.begins_with("--walk162-shots="):
			var sh: Node = load("res://scripts/level/walk162/walk162_shots.gd").new(); L.add_child(sh)
		if a.begins_with("--walk162-audit="):
			var au: Node = load("res://scripts/level/walk162/walk162_audit.gd").new(); au.set("spec", a.substr(16)); L.add_child(au)
		if a.begins_with("--walk162-hammer="):
			var h: Node = load("res://scripts/level/walk162/walk162_hammer.gd").new(); h.set("spec", a.substr(17)); L.add_child(h)
