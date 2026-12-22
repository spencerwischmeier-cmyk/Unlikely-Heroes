extends RefCounted
## a693: late file. Dev logger only: how a672's and a674's ambience sits in fights (scripts/level/a693/a693_log.gd).
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--a693-log="):
			var p := Node.new(); p.set_script(load("res://scripts/level/a693/a693_log.gd")); p.name = "A693Log"; L.add_child(p)
