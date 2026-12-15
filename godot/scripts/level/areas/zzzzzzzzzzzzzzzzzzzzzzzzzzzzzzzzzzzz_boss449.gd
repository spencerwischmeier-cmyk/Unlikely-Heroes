extends RefCounted
## boss449 (the Crane Bot's rivet fan reads like its slam; tip cards step aside for a crane tell), `--no-boss449`, PC only.
static func build(L) -> void:
	var M := preload("res://scripts/level/boss449/boss449.gd")
	if M.usable():
		var m := Node.new(); m.set_script(M); m.name = "Boss449"; L.add_child.call_deferred(m)
