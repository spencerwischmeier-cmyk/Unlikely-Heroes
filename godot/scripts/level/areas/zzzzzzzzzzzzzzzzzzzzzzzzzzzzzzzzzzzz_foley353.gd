extends RefCounted
## foley353: late file. Adds Vesk's movement-sound node (scripts/level/foley353/foley353.gd); with --no-foley353 only when logging.
static func build(L) -> void:
	var F := preload("res://scripts/level/foley353/foley353.gd")
	var logging := false
	for x in OS.get_cmdline_user_args(): if x.begins_with("--foley353"): logging = true
	if F.ON or logging:
		var n := Node.new(); n.set_script(F); n.name = "Foley353"; L.add_child(n)
