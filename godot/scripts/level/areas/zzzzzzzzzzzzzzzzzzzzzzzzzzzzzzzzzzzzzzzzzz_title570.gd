extends RefCounted
## title570: dev only. `--title570-shots=<dir>` = stills of the title screen, with and without --no-title570, then quits.
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--title570-shots="):
			var h := Node.new(); h.set_script(load("res://scripts/level/title570/title570_shots.gd")); h.name = "Title570Shots"
			h.set("dir", a.substr(17)); L.add_child(h)
