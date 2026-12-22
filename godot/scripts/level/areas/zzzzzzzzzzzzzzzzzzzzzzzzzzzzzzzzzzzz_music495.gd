extends RefCounted
## music495: late file. The music varies instead of looping (scripts/level/music495/music495.gd). `--no-music495` = off;
## `--music495-log[=file]` = what plays, how it is layered and how often it repeats (music495_log.gd).
static func build(L) -> void:
	var M := preload("res://scripts/level/music495/music495.gd")
	if M.usable(): var n: Node = M.new(); n.name = "Music495"; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--music495-log"): var g: Node = load("res://scripts/level/music495/music495_log.gd").new(); g.name = "Music495Log"; L.add_child(g)
