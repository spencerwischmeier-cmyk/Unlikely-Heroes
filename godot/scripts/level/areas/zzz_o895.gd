extends RefCounted
## o895's count and pictures (dev only); the game's part is called from string539, tree549 and plaza.
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--o895-look"): L.add_child((load("res://scripts/level/o895/o895_look.gd") as Script).new()); return
