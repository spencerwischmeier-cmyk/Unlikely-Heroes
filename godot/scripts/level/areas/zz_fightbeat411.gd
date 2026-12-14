extends RefCounted
## fightbeat411 (fight starts and ends feel like events): see scripts/level/fightbeat411/fightbeat411.gd.
static func build(L) -> void:
	if Array(OS.get_cmdline_user_args()).any(func(x): return String(x).begins_with("--fightbeat411-log")):
		var p := Node.new(); p.name = "Fightbeat411Log"; p.set_script(preload("res://scripts/level/fightbeat411/fightbeat411_log.gd"))
		L.add_child(p)
