extends RefCounted
## life496: late file. The crowd's walk grid stops walking through thin props (scripts/level/life496/life496.gd): cells
## a thin collider crosses are blocked once the grid is final, where that keeps the grid in one piece.
## `--no-life496` = off, `--life496-log` prints what it did.
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--no-life496"): return
	var n := Node.new(); n.set_script(load("res://scripts/level/life496/life496.gd")); n.name = "Life496"; L.add_child(n)
