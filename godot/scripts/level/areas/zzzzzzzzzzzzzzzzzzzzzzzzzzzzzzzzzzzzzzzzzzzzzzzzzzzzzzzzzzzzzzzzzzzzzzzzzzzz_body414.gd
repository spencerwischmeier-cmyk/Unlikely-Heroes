extends RefCounted
## body414: Vesk's own body never hides what the player is aiming at (scripts/level/body414/body414.gd;
## `--no-body414` turns it off). `--body414-log=<tsv>` adds the logger (body414_log.gd).

static func build(L) -> void:
	var path := "res://scripts/level/body414/body414.gd"
	if ResourceLoader.exists(path):
		var C = load(path)
		if C.ON:
			var n: Node = C.new(); n.name = "Body414"; L.add_child(n)
			print("[body414] yard posters as camera units: %d" % C.add_posters(L))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--body414-log="):
			var lg: Node = preload("res://scripts/level/body414/body414_log.gd").new(); lg.name = "Body414Log"; L.add_child(lg)
			break
	if OS.get_cmdline_user_args().has("--body414-droplog") or OS.get_cmdline_user_args().has("--body414-dropcases"):
		var dl: Node = load("res://scripts/level/body414/body414_droplog.gd").new(); dl.name = "Body414Drop"; L.add_child(dl)
