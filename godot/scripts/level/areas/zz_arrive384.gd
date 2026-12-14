extends RefCounted
## arrive384 (enemies arrive in a way the player can see and believe): see scripts/level/arrive384/arrive384.gd.
static func build(L) -> void:
	var a := OS.get_cmdline_user_args()
	if Array(a).any(func(x): return x.begins_with("--arrive384-log") or x.begins_with("--arrive384-shots")):
		var p := Node.new(); p.name = "Arrive384Log"; p.set_script(preload("res://scripts/level/arrive384/arrive384_log.gd"))
		L.add_child(p)
