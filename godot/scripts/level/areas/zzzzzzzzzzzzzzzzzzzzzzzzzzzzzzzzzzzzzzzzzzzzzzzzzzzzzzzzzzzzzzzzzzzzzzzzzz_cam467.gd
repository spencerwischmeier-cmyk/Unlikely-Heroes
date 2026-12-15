extends RefCounted
## cam467: low boss-arena stacks the boom may pass (they hide) after a deck drop (scripts/level/cam467/). `--no-cam467` off.

static func build(L) -> void:
	var path := "res://scripts/level/cam467/cam467.gd"
	if ResourceLoader.exists(path):
		var C = load(path)
		if C.ON:
			var n: Node = C.new(); n.name = "Cam467"; L.add_child(n)
	for a in OS.get_cmdline_user_args(): if a.begins_with("--cam467-log="): L.add_child(load("res://scripts/level/cam467/cam467_log.gd").new())
	if OS.get_cmdline_user_args().has("--cam467-what"): L.add_child(preload("res://scripts/level/cam467/cam467_what.gd").new())
