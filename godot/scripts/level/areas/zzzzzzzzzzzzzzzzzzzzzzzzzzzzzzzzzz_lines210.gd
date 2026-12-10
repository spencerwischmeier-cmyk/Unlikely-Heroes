extends RefCounted
## lines210: late file. Story line timing after the voice changes (voice176 budgets, PA holds, cutscenes).
## `--lines210-log` adds the timing log (level/lines210/lines210_log.gd). `--no-lines210` = fixes off.

static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--lines210-log"):
		var n: Node = load("res://scripts/level/lines210/lines210_log.gd").new(); n.name = "Lines210Log"; L.add_child(n)
	if not OS.get_cmdline_user_args().has("--no-lines210"):
		var f: Node = load("res://scripts/level/lines210/lines210.gd").new(); f.name = "Lines210"; L.add_child(f)
