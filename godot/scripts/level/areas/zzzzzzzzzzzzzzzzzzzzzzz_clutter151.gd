extends RefCounted
## clutter151: Depot bays 1-3 calm-down proposal (data in scripts/level/clutter151/clutter151_list.gd).
##   --clutter151          applies the REMOVE / MOVE list (default OFF: the game is unchanged until approved)
##   --no-clutter151       forces it off (house style)
##   --clutter151-audit    prints everything near the bays and the pairs that interpenetrate, then quits (dev tool)
const D := "res://scripts/level/clutter151/"

static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--clutter151-audit"):
		var a: Node = load(D + "audit.gd").new(); a.name = "Clutter151Audit"; L.add_child(a)
	if not args.has("--no-clutter151"):   # on by default: Spencer approved the bays 1-3 clean-up 2026-12-08
		var n: Node = load(D + "apply.gd").new(); n.name = "Clutter151"; L.add_child(n)
