extends RefCounted
## melee330: late file. Wrench hit honesty (level/melee330/). `--melee330-log[=out]` adds the swing logger,
## `--melee330-bot` the human-like fighter that drives it (needs --enemy-test=zone --story-from=<zone> and --et-god).

static func build(L) -> void:
	var a := Array(OS.get_cmdline_user_args())
	var bot: bool = a.any(func(x): return String(x) == "--melee330-bot")
	if bot or a.any(func(x): return String(x).begins_with("--melee330-log")):
		var g: Node = load("res://scripts/level/melee330/melee330_log.gd").new(); g.name = "Melee330Log"; L.add_child(g)
	if bot:
		var b: Node = load("res://scripts/level/melee330/melee330_bot.gd").new(); b.name = "Melee330Bot"; L.add_child(b)
	if a.any(func(x): return String(x).begins_with("--melee330-stage=")):
		var st: Node = load("res://scripts/level/melee330/melee330_stage.gd").new(); st.name = "Melee330Stage"; L.add_child(st)
