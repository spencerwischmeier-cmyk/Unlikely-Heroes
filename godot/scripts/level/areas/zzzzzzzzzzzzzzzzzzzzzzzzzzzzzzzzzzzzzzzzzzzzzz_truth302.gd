extends RefCounted
## truth302: lines say true things. The fixes live in level/truth302/truth302.gd (off with `--no-truth302`);
## `--truth302-log[=out.tsv]` adds the state-stamped line / hint / toast logger.

static func build(L) -> void:
	var T := preload("res://scripts/level/truth302/truth302.gd")
	if T.on():
		var n := Node.new(); n.set_script(load("res://scripts/level/truth302/truth302_live.gd")); n.name = "Truth302"
		L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--truth302-log"):
			var g := Node.new(); g.set_script(load("res://scripts/level/truth302/truth302_log.gd")); g.name = "Truth302Log"
			L.add_child(g)
			break
