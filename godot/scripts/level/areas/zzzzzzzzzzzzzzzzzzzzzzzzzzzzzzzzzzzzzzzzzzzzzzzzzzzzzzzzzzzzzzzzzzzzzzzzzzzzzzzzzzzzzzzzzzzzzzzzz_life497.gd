extends RefCounted
## life497: late file. Moves react44 / react71 props off the shuttle queue line (scripts/level/life497/life497.gd).
## `--no-life497` = off, `--life497-log` prints what moved.
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--no-life497"): return
	var n := Node.new(); n.set_script(load("res://scripts/level/life497/life497.gd")); n.name = "Life497"; L.add_child(n)
