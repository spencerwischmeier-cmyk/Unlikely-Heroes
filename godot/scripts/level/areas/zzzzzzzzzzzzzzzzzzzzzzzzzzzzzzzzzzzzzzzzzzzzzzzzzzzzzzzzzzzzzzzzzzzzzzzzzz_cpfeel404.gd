extends RefCounted
## cpfeel404: checkpoints and respawns feel smooth (scripts/level/cpfeel404/cpfeel404.gd). `--no-cpfeel404` turns it off;
## `--cpfeel404-log=<tsv>` adds the logger (cpfeel404_log.gd).

static func build(L) -> void:
	var path := "res://scripts/level/cpfeel404/cpfeel404.gd"
	if ResourceLoader.exists(path):
		var C = load(path)
		if C.ON:
			var n: Node = C.new(); n.name = "Cpfeel404"; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cpfeel404-log="):
			var lg: Node = preload("res://scripts/level/cpfeel404/cpfeel404_log.gd").new(); lg.name = "Cpfeel404Log"; L.add_child(lg)
			break
