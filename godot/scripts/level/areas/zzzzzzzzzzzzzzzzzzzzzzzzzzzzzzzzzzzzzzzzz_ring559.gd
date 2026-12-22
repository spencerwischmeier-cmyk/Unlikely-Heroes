extends RefCounted
## ring559: late file. The side jobs' rings, pads and stamps and the turbines' lamp cables, drawn finer on PC
## (scripts/level/ring559/ring559.gd). `--no-ring559` = off. `--ring559-shots=<dir>` = stills, `--ring559-check` = a headless check (dev).
static func build(L) -> void:
	var X := preload("res://scripts/level/ring559/ring559.gd")
	if X.on(): X.watch(L)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ring559-shots="):
			var h := Node.new(); h.set_script(load("res://scripts/level/ring559/ring559_shots.gd")); h.name = "Ring559Shots"
			h.set("dir", a.substr(16)); L.add_child(h)
		elif a == "--ring559-check":
			var k := Node.new(); k.set_script(load("res://scripts/level/ring559/ring559_check.gd")); k.name = "Ring559Check"; L.add_child(k)
