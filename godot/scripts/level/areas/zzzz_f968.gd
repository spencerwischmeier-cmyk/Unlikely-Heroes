extends RefCounted
## f968: Dodger keeps out of drawn things his other rules don't know (scripts/level/f968).
static func build(L) -> void:
	if " ".join(OS.get_cmdline_user_args()).contains("--f968-"):
		var n: Node = load("res://scripts/level/f968/f968_where.gd").new(); n.name = "F968Where"; L.add_child(n)
