extends RefCounted
## eanim496 (no ball skid, no crew head snap): see scripts/level/eanim496/eanim496.gd. `--no-eanim496` = off.
static func build(L) -> void:
	var args := Array(OS.get_cmdline_user_args())
	if args.any(func(x): return String(x).begins_with("--eanim496-")):
		var p: Node = load("res://scripts/level/eanim496/eanim496_log.gd").new(); p.name = "Eanim496Log"; L.add_child(p)
	if args.has("--no-eanim496"): return
	var n: Node = load("res://scripts/level/eanim496/eanim496.gd").new(); n.name = "Eanim496"; L.add_child(n)
