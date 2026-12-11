extends RefCounted
## music239: late file. Music handoffs (scripts/level/music239/music239.gd). `--no-music239` = off;
## `--music239-log[=out]` = the transition timeline (music239_log.gd).

static func build(L) -> void:
	var a := Array(OS.get_cmdline_user_args())
	if a.any(func(x): return String(x).begins_with("--music239-log")):
		var g: Node = load("res://scripts/level/music239/music239_log.gd").new(); g.name = "Music239Log"; L.add_child(g)
	if a.has("--no-music239") or not ResourceLoader.exists("res://scripts/level/music239/music239.gd"): return
	var n: Node = load("res://scripts/level/music239/music239.gd").new(); n.name = "Music239"; L.add_child(n)
