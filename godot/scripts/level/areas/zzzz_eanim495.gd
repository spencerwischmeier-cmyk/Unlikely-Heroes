extends RefCounted
## eanim495 (enemy animation in motion): see scripts/level/eanim495/eanim495.gd. `--no-eanim495` = off.
static func build(L) -> void:
	var args := Array(OS.get_cmdline_user_args())
	if args.any(func(x): return String(x).begins_with("--eanim495-log")) or args.any(func(x): return String(x).begins_with("--eanim495-drive")):
		var p: Node = load("res://scripts/level/eanim495/eanim495_log.gd").new(); p.name = "Eanim495Log"; L.add_child(p)
	if args.has("--no-eanim495"): return
	if ResourceLoader.exists("res://scripts/level/eanim495/eanim495.gd"):
		var n: Node = load("res://scripts/level/eanim495/eanim495.gd").new(); n.name = "Eanim495"; L.add_child(n)
