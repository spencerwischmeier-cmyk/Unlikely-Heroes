extends Node
## truth302 live half: remembers the one-shot place quips and Gizmart's first words in the save (truth302.gd note_line).

func _ready() -> void:
	Snd.line_started.connect(_on_line)

func _on_line(id: String, _sp: String, _text: String) -> void:
	preload("res://scripts/level/truth302/truth302.gd").note_line(id)

## `--truth302-demo=rebind` (with --shot): binds Jump to Enter, Wrench to G and move to IJKL, then shows the first objective and
## a hint card, so a still shows the words following the bindings. `--truth302-demo=default` shows them unbound.
func _enter_tree() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--truth302-demo="): _demo.call_deferred(a.get_slice("=", 1))

func _demo(mode: String) -> void:
	print("[truth302] demo ", mode)
	await get_tree().create_timer(4.0, true, false, true).timeout
	print("[truth302] demo go")
	var T := preload("res://scripts/level/truth302/truth302.gd")
	if mode == "rebind":
		var P := preload("res://scripts/pc_settings.gd")
		P.keys["jump"] = ["k:%d" % KEY_ENTER, ""]; P.keys["melee"] = ["k:%d" % KEY_G, ""]
		P.keys["move_forward"] = ["k:%d" % KEY_I, ""]; P.keys["move_left"] = ["k:%d" % KEY_J, ""]
		P.keys["move_back"] = ["k:%d" % KEY_K, ""]; P.keys["move_right"] = ["k:%d" % KEY_L, ""]
	Game.objective_set.emit("demo", "Find Dodger on top of the scrap pile (WASD to run, Space to jump)")
	var how := T.kb("Step out of the ring, or swing first (F): the wrench sends it back at its friends.")
	Game.hud.toast("RED RING = BOOM", how, Color(1.0, 0.45, 0.3), 30.0)
	Game.hud._subtitle("", "dodger", T.kb("Run: (WASD to run, Space to jump). Swing: (F to swing). ") + how)
	Game.hud.sub_t = 60.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--truth302-png="):
			for i in 150: await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(a.get_slice("=", 1)); print("[truth302] saved ", a.get_slice("=", 1)); get_tree().quit()
