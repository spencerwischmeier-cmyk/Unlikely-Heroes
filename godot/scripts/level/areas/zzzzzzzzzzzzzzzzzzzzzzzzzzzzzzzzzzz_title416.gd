## title416: title screen to first control as one smooth move (scripts/level/title416/title416.gd). `--no-title416`.
static func build(L) -> void:
	var T := preload("res://scripts/level/title416/title416.gd")
	if not T.ON: return
	# the connection goes with the level (a reload builds a new one)
	var n := Node.new(); n.name = "Title416"
	L.add_child(n)
	Game.cutscene_finished.connect(T.on_cut_done)
	n.tree_exiting.connect(func(): if Game.cutscene_finished.is_connected(T.on_cut_done): Game.cutscene_finished.disconnect(T.on_cut_done))
