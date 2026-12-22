extends RefCounted
## uisnd374: late file. The family trims run from Snd's hooks (scripts/level/uisnd374/uisnd374.gd); this adds the PC
## UI bus / silent-event node (uisnd374_live.gd) and, with `--uisnd374-log=<file>`, starts the logger.
static func build(L) -> void:
	var U := preload("res://scripts/level/uisnd374/uisnd374.gd")
	if U.ON and not U.Device.phone() and (U.live == null or not is_instance_valid(U.live)):
		var n := Node.new(); n.set_script(preload("res://scripts/level/uisnd374/uisnd374_live.gd")); n.name = "Uisnd374Live"
		L.get_tree().root.add_child.call_deferred(n)
	if U.LOG: load("res://scripts/level/uisnd374/uisnd374_log.gd").ensure()
