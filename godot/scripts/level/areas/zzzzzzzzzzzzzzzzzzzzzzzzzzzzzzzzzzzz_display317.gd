extends RefCounted
## display317: late file. `--display317-probe[=<context>]` / `--d317-dump=<file>` add the display-change checker
## (scripts/level/display317/display317_probe.gd) on the root.
static func build(L: Node3D) -> void:
	var on := false
	for a in OS.get_cmdline_user_args(): if a.begins_with("--display317-probe") or a.begins_with("--d317-dump="): on = true
	if on:
		var p: Node = load("res://scripts/level/display317/display317_probe.gd").new(); p.name = "Display317Probe"
		L.get_tree().root.add_child.call_deferred(p)
