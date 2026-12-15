extends RefCounted
## cam462: boss fight lens blackouts, beta pass 65 (scripts/level/cam462/). `--no-cam462` turns the fix off;
## `--cam462-log=<tsv>` adds the per-frame lens logger (cam462_log.gd).

static func build(L) -> void:
	var path := "res://scripts/level/cam462/cam462.gd"
	if ResourceLoader.exists(path):
		var C = load(path)
		if C.ON:
			var n: Node = C.new(); n.name = "Cam462"; L.add_child(n)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cam462-log="):
			var lg: Node = preload("res://scripts/level/cam462/cam462_log.gd").new(); lg.name = "Cam462Log"; L.add_child(lg)
			break
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cam462-shots="): L.add_child(preload("res://scripts/level/cam462/cam462_shots.gd").new()); break
	if OS.get_cmdline_user_args().has("--cam462-mats"): L.add_child(preload("res://scripts/level/cam462/cam462_mats.gd").new())
