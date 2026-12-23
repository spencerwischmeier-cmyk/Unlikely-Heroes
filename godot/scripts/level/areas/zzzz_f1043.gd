extends RefCounted
## f1043: the Crane Bot fight's fairness logger (scripts/level/f1043).
static func build(L) -> void:
	if " ".join(OS.get_cmdline_user_args()).contains("--f1043-log="):
		var n: Node = preload("res://scripts/level/load614/load614.gd").dev("res://scripts/level/f1043/f1043_log.gd").new(); n.name = "F1043Log"; L.add_child(n)
