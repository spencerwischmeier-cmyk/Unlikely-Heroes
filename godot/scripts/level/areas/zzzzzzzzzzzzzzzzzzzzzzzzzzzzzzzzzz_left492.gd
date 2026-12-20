extends RefCounted
## left492: late file. Dev tool `--left492-who=x,z[,r]` (level/left492/). The game changes are hooked in
## crowd488 (the docks citizen) and the life passes (start ripple); `--no-left492` turns them off.

static func build(L) -> void:
	if preload("res://scripts/level/left492/left492.gd").ON:
		var tk := Node.new(); tk.set_script(load("res://scripts/level/left492/left492_tick.gd")); tk.name = "Left492Tick"; L.add_child(tk)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--left492-who="):
			var d: Node = load("res://scripts/level/left492/left492_dev.gd").new(); d.name = "Left492Dev"; L.add_child(d)
			return
