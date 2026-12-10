extends RefCounted
## poles184: hides the tall black sign posts on the two bridges (see scripts/level/poles184/poles184.gd). `--no-poles184` = off.
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--no-poles184"): return
	var n: Node = load("res://scripts/level/poles184/poles184.gd").new(); n.name = "Poles184"; L.add_child(n)
