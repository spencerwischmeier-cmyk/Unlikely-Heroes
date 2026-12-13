extends RefCounted
## ears326: late file. Hearing enemies you can't see (level/ears326/ears326.gd; `--no-ears326` off).
## `--ears326-log` adds the off-screen attack logger (ears326_log.gd).

static func build(L) -> void:
	var E: Node = load("res://scripts/level/ears326/ears326.gd").new(); E.name = "Ears326"; L.add_child(E)
	if OS.get_cmdline_user_args().has("--ears326-log"):
		var G: Node = load("res://scripts/level/ears326/ears326_log.gd").new(); G.name = "Ears326Log"; L.add_child(G)
