extends RefCounted
## fix343: late file (beta pass 47 follow-ups; scripts/level/fix343/, `--no-fix343` = off). `--fix343-sign-probe` adds the sign probe.
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--fix343-sign-probe"):
		var p: Node = load("res://scripts/level/fix343/fix343_signprobe.gd").new(); p.name = "Fix343SignProbe"; L.add_child(p)
	if " ".join(OS.get_cmdline_user_args()).contains("--fix343-stack-probe"):
		var q: Node = load("res://scripts/level/fix343/fix343_stackprobe.gd").new(); q.name = "Fix343StackProbe"; L.add_child(q)
	if OS.get_cmdline_user_args().has("--fix343-spot-probe"):
		var r: Node = load("res://scripts/level/fix343/fix343_spotprobe.gd").new(); r.name = "Fix343SpotProbe"; L.add_child(r)
	var F := preload("res://scripts/level/fix343/fix343.gd")
	if F.on(): F.build(L)
