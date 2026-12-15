extends RefCounted
## lance465: late file. Dev check only (`--lance465-check`, scripts/level/lance465/lance465_check.gd): the Arc Lancer beam
## and arc lines (combat.gd beam_basis) are drawn from the muzzle to the hit point.
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--lance465-check"):
		var p: Node = load("res://scripts/level/lance465/lance465_check.gd").new(); p.name = "Lance465Check"; L.add_child(p)
