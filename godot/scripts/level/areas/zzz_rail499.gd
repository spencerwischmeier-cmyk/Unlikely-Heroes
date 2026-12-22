extends RefCounted
## rail499: tools only. `--rail499-log` adds the ride logger (rail499_log.gd).
static func build(L) -> void:
	if not OS.get_cmdline_user_args().has("--rail499-log"): return
	var n: Node = load("res://scripts/level/rail499/rail499_log.gd").new(); n.name = "Rail499Log"
	L.add_child(n)
