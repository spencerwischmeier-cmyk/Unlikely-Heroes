extends RefCounted
## tell259: late file. Enemy attack tells (scripts/level/tell259/). `--no-tell259` = off; `--tell259-log[=out]` = the hit / tell logger.

static func build(L) -> void:
	var a := Array(OS.get_cmdline_user_args())
	if a.any(func(x): return String(x).begins_with("--tell259-log")):
		var g: Node = load("res://scripts/level/tell259/tell259_log.gd").new(); g.name = "Tell259Log"; L.add_child(g)
	if a.any(func(x): return String(x).begins_with("--tell259-view=")):
		var v: Node = load("res://scripts/level/tell259/tell259_view.gd").new(); v.name = "Tell259View"; L.add_child(v)
	if a.has("--no-tell259") or not ResourceLoader.exists("res://scripts/level/tell259/tell259.gd"): return
	var n: Node = load("res://scripts/level/tell259/tell259.gd").new(); n.name = "Tell259"; L.add_child(n)
