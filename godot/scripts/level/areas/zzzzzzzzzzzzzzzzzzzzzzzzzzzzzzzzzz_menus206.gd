extends RefCounted
## menus206: late file. Menus and controls QA on PC (keyboard + mouse and a PS5 pad over the title, pause,
## settings, moves / side jobs, level progress and Gizmart). The fixes live in level/menus206/menus206.gd
## (`--no-menus206` = off); `--menus206-walk` runs the scripted menu walk (level/menus206/menus206_walk.gd).

static func build(L) -> void:
	if not OS.get_cmdline_user_args().has("--no-menus206"):
		var n: Node = preload("res://scripts/level/menus206/menus206.gd").new(); n.name = "Menus206"
		L.add_child(n)
	if OS.get_cmdline_user_args().has("--menus206-walk"):
		var w: Node = load("res://scripts/level/menus206/menus206_walk.gd").new(); w.name = "Menus206Walk"
		L.add_child(w)
