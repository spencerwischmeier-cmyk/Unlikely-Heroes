extends RefCounted
## audit168: dev-only still tour of the main route. `--audit168-shots=<prefix>` (see scripts/level/audit168/audit168_shots.gd). Changes nothing else; `--no-audit168` = off.
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--no-audit168"): return
	for a in args:
		if a.begins_with("--audit168-shots="):
			var sh: Node = load("res://scripts/level/audit168/audit168_shots.gd").new(); L.add_child(sh)
