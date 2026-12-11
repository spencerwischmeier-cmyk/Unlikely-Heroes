extends RefCounted
## repeat271: things a player hears or sees too often (lines, sounds, hints, canned clips). The fixes live in
## level/repeat271/repeat271.gd (off with `--no-repeat271`); `--repeat271-log[=out.tsv]` adds the logger.

static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--repeat271-log"):
			var g := Node.new(); g.set_script(load("res://scripts/level/repeat271/repeat271_log.gd")); g.name = "Repeat271Log"
			L.add_child(g)
			break
