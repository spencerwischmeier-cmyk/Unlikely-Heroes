extends RefCounted
## screen508: late file (after air499). Far garden falls and water stop asking for a copy of the whole picture on PC
## (scripts/level/screen508/screen508.gd). `--no-screen508` = off.
static func build(L) -> void:
	var S = load("res://scripts/level/screen508/screen508.gd")
	if OS.get_cmdline_user_args().has("--screen508-views"): L.add_child(load("res://scripts/level/screen508/screen508_views.gd").new())
	if not S.on(): return
	var n: Node = S.new(); n.name = "Screen508"; n.L = L; L.add_child(n)
