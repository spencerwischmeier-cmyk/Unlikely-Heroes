extends RefCounted
## life163: still spots on the main route come to life (scripts/level/life163/life163.gd). `--no-life163` leaves it out; PC tier only.
## Dev: `--life163-audit=<prefix>` (motion audit of the main route, see life163_shots.gd), `--life163-shots=<prefix>` (before/after stills).
const M := preload("res://scripts/level/life163/life163.gd")

static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--life163-names"):
		load("res://scripts/level/life163/life163_shots.gd").names(L); L.get_tree().quit()
	for a in args:
		if a.begins_with("--life163-inv="):
			load("res://scripts/level/life163/life163_shots.gd").inventory(L, a.substr(14)); L.get_tree().quit()
		if a.begins_with("--life163-audit="):
			var sh: Node = load("res://scripts/level/life163/life163_shots.gd").new(); sh.name = "Life163Audit"
			sh.L = L; sh.prefix = a.substr(16); L.add_child(sh)
	var still_only := false
	if not M.on():
		for a in args: if a.begins_with("--life163-shots="): still_only = true   # the "before" stills: same spots, nothing moves
		if not still_only: return
	var n: Node = M.new(); n.name = "Life163"; n.L = L; n.still_only = still_only
	L.add_child(n)
