extends RefCounted
## stain504: dev stills only (`--stain504-shots=<dir>`). The sharper marks are hooked where look46 / look64 / look68 make their masks.
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--stain504-shots="):
			var h := Node.new(); h.set_script(load("res://scripts/level/stain504/stain504_shots.gd")); h.name = "Stain504Shots"
			h.set("dir", a.substr(17)); L.add_child(h)
