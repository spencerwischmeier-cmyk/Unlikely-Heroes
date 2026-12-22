extends RefCounted
## sound497: late file. The dev logger (`--sound497-log[=out]`) and drive (`--sound497-drive`) of the footstep and body foley pass.
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sound497-log"):
			L.add_child(load("res://scripts/level/sound497/sound497_log.gd").new())
		elif a.begins_with("--sound497-drive"):
			L.add_child(load("res://scripts/level/sound497/sound497_drive.gd").new())
		elif a == "--sound498-drive" or a.begins_with("--sound499-walk"):
			L.add_child(load("res://scripts/level/sound498/sound498_drive.gd").new())
