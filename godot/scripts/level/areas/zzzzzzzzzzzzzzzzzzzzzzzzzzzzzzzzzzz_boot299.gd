extends RefCounted
## boot299: the first seconds after a level load. Fixes live in level/boot299/boot299.gd (`--no-boot299`);
## `--boot299=<case,...>` adds the start-up logger/driver (level/boot299/boot299_log.gd) on the tree root once.

static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--boot299="):
			var root: Window = (Engine.get_main_loop() as SceneTree).root
			if root.get_node_or_null("Boot299Log") == null:
				var g := Node.new(); g.set_script(load("res://scripts/level/boot299/boot299_log.gd")); g.name = "Boot299Log"
				root.add_child.call_deferred(g)
			break
