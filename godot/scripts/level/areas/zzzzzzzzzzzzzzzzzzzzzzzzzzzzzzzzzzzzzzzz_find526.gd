extends RefCounted
## find526: late file. The props the small finds hang on, drawn finer on PC (scripts/level/find526/find526.gd). `--no-find526` = off.
## `--find526-shots=<dir>` = stills (dev).
static func build(L) -> void:
	var X := preload("res://scripts/level/find526/find526.gd")
	if X.on(): X.dress.call_deferred(L)        # files named zzzz_ and longer run before the w_ ones that place these props
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--find526-shots="):
			var h := Node.new(); h.set_script(load("res://scripts/level/find526/find526_shots.gd")); h.name = "Find526Shots"
			h.set("dir", a.substr(16)); L.add_child(h)
