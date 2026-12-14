extends RefCounted
## flinch403 (enemies react to hits in a readable, varied way): see scripts/level/flinch403/flinch403.gd.
static func build(L) -> void:
	if Array(OS.get_cmdline_user_args()).any(func(x): return String(x).begins_with("--flinch403-log")):
		var p := Node.new(); p.name = "Flinch403Log"; p.set_script(preload("res://scripts/level/flinch403/flinch403_log.gd"))
		L.add_child(p)
	if Array(OS.get_cmdline_user_args()).any(func(x): return String(x).begins_with("--flinch403-shots")):
		var q := Node.new(); q.name = "Flinch403Shots"; q.set_script(preload("res://scripts/level/flinch403/flinch403_shots.gd"))
		L.add_child(q)
	if Array(OS.get_cmdline_user_args()).any(func(x): return String(x).begins_with("--flinch403-boss")):
		var r := Node.new(); r.name = "Flinch403Boss"; r.set_script(preload("res://scripts/level/flinch403/flinch403_boss.gd"))
		L.add_child(r)
