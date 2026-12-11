extends RefCounted
## flake265: late file. `--flake265-check=<file>` loads every script listed in <file> (one res:// path a line) and
## prints the ones that fail to compile, then quits (a check after a project-wide edit).
## `--flake265-quit-test` (headless, with --no-title --no-cutscenes --save=<name>): 8 s in, presses Quit to Title the
## way the pause menu does, then checks the scene came back and quits 6 s later (count SCRIPT ERRORs in the log).

static func build(_L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--flake265-check="):
			var bad := 0; var n := 0
			for p in FileAccess.get_file_as_string(a.substr(17)).split("\n", false):
				n += 1
				var s = load(p)
				if not (s is GDScript) or not (s as GDScript).can_instantiate(): bad += 1; print("[flake265] does not compile: ", p)
			print("[flake265] checked %d scripts, %d fail" % [n, bad])
			Engine.get_main_loop().quit()
	if OS.get_cmdline_user_args().has("--flake265-quit-test"):
		var tree := Engine.get_main_loop() as SceneTree
		if not Game.has_meta("f265_quit"):
			Game.set_meta("f265_quit", true)
			tree.create_timer(8.0).timeout.connect(func():
				var m: Node = Game.main.get_node_or_null("Menus") if is_instance_valid(Game.main) else null
				print("[flake265] quit to title from ", m)
				if m: m.call("_quit_to_title"))
		else:
			print("[flake265] the scene was rebuilt after Quit to Title")
			tree.create_timer(6.0).timeout.connect(func(): print("[flake265] quit test done"); tree.quit())
