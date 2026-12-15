extends RefCounted
## oldsave450: late file. Dev only: `--oldsave450-probe` adds the old-save probe (oldsave450/oldsave450_probe.gd) on the
## tree root. Nothing else at runtime.
static func build(_L) -> void:
	if not OS.get_cmdline_user_args().has("--oldsave450-probe"): return
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	if root.get_node_or_null("OldSave450Probe") == null:
		var p: Node = load("res://scripts/level/oldsave450/oldsave450_probe.gd").new(); p.name = "OldSave450Probe"
		root.add_child.call_deferred(p)
