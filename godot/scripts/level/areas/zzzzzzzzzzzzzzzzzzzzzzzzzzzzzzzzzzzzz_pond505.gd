extends RefCounted
## pond505: late file. The plaza fountain's pool drawn as water on PC (scripts/level/pond505/pond505.gd). `--no-pond505` = off.
## `--pond505-shots=<dir>` = stills (dev).
static func build(L) -> void:
	var X := preload("res://scripts/level/pond505/pond505.gd")
	if X.ON and not X.Device.lite(): L.add_child(X.new())
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--pond505-shots="):
			var h := Node.new(); h.set_script(load("res://scripts/level/pond505/pond505_shots.gd")); h.name = "Pond505Shots"
			h.set("dir", a.substr(16)); L.add_child(h)
