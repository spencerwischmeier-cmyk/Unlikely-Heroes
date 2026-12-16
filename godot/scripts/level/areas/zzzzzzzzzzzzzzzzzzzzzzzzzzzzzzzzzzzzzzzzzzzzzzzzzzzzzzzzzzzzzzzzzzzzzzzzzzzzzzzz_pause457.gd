extends RefCounted
## pause457: late file. Dev only: `--pause457-probe[=states]` adds the pause / resume probe (pause457/pause457_probe.gd)
## on the tree root.
static func build(_L) -> void:
	var on := false
	for a in OS.get_cmdline_user_args(): if a.begins_with("--pause457-probe"): on = true
	if not on: return
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	if root.get_node_or_null("Pause457Probe") == null:
		var p: Node = load("res://scripts/level/pause457/pause457_probe.gd").new(); p.name = "Pause457Probe"
		root.add_child.call_deferred(p)
