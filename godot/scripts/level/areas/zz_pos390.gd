extends RefCounted
## pos390 (enemies pick sensible spots to fight from): see scripts/level/pos390/pos390.gd.
static func build(L) -> void:
	if Array(OS.get_cmdline_user_args()).any(func(x): return x.begins_with("--pos390-log") or x.begins_with("--pos390-shots")):
		var p := Node.new(); p.name = "Pos390Log"; p.set_script(preload("res://scripts/level/pos390/pos390_log.gd"))
		L.add_child(p)
