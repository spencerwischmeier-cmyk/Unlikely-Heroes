extends RefCounted
## musicint389: late file. The music swells and settles with what the player does (scripts/level/musicint389/), plus
## the logger (`--musicint389-log=<file>`) and the idle driver (`--musicint389-idle=<s>`).
static func build(L) -> void:
	var M := preload("res://scripts/level/musicint389/musicint389.gd")
	if M.usable() and (M.inst == null or not is_instance_valid(M.inst)):
		var m := Node.new(); m.set_script(M); m.name = "MusicInt389"; L.add_child(m)
	var W = preload("res://scripts/level/load614/load614.gd").dev("res://scripts/level/musicint389/musicint389_log.gd")
	if W and W.wanted() and L.get_tree().root.get_node_or_null("MusicInt389Log") == null:
		var n := Node.new(); n.set_script(W); n.name = "MusicInt389Log"; L.get_tree().root.add_child.call_deferred(n)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--musicint389-idle="):
			var d := Node.new(); d.set_script(load("res://scripts/level/musicint389/musicint389_idle.gd")); d.name = "MusicInt389Idle"; L.add_child(d)
