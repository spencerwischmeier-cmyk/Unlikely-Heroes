extends RefCounted
## death407 (enemy deaths are satisfying and never confusing): see scripts/level/death407/death407.gd.
static func build(L) -> void:
	var args := Array(OS.get_cmdline_user_args())
	if args.any(func(x): return String(x).begins_with("--death407-log")):
		var p := Node.new(); p.name = "Death407Log"; p.set_script(preload("res://scripts/level/death407/death407_log.gd"))
		L.add_child(p)
	if args.has("--death407-drive"):
		var q := Node.new(); q.name = "Death407Drive"; q.set_script(preload("res://scripts/level/death407/death407_drive.gd"))
		L.add_child(q)
