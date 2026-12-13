extends Node
## crisp337 shots (`--crisp337-shots=<dir>/<tag>`, test-only). Puts every kind of UI text on screen in turn and saves
## the whole frame at the window's own pixel size: the HUD (toast, small toast, subtitle, prompt, boss bar, objective),
## the pause card, each PC settings tab, the moves page, the progress page and the Gizmart shop; with
## `--crisp337-title` only the title screen. Run at several window sizes (xvfb screen + --resolution); the scorer
## (tools/c337_score.py) compares the same text across sizes. `--crisp337-flat` draws no 3D (UI over the clear
## colour), so 4K runs are quick and every 16:9 size has the same layout. Quits when done.
var out := ""
var title_only := false
var scale3d := 0.0
var settle := 6.0
var F := preload("res://scripts/level/flake265/flake265.gd")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--crisp337-shots="): out = a.substr(17)
		if a == "--crisp337-title": title_only = true
		if a == "--crisp337-flat": get_viewport().disable_3d = true   # the UI alone over the clear colour (fast at 4K; same layout)
		if a.begins_with("--crisp337-wait="): settle = a.substr(16).to_float()
		if a.begins_with("--crisp337-scale3d="): scale3d = a.substr(19).to_float()   # (render scale, as pc_settings sets it)
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	_run()

func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout

func _shot(name: String) -> void:
	if scale3d > 0.0: get_viewport().scaling_3d_scale = scale3d   # (set at each shot: the level's own quality code sets it at start)
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("%s_%s.png" % [out, name])
	var vp := get_viewport()
	print("[c337] shot %s %s window %s visible %s 3d-scale %.2f" % [out.get_file(), name, vp.size, vp.get_visible_rect().size, vp.scaling_3d_scale])

func _menus() -> Node:
	return Game.main.get_node_or_null("Menus") if Game.main else null

func _shop() -> Node:
	for n in get_tree().root.find_children("*", "Node", true, false):
		var s: Script = n.get_script()
		if s and s.resource_path.ends_with("systems/gizmart.gd"): return n
	return null

func _run() -> void:
	for i in 1200:
		if Game.main and _menus() and (title_only and _menus().state == "title" or not title_only and Game.player and Game.hud): break
		await _wait(0.1)
	await _wait(settle)
	var m := _menus()
	if title_only:
		await _shot("title"); get_tree().quit(); return
	var hud = Game.hud
	hud.toast("LUCKY WASHER  1/3", "Lucky! Trade washers for cosmetics and cheats.", hud.GOLD)
	hud.toast_small("+12 SEEKER HIVE AMMO", Color(1.0, 0.8, 0.25))
	hud.show_prompt("E   SHOP AT GIZMART")
	hud.set_boss("CRANE BOT", 0.62)
	Snd.line_started.emit("c337_test", "dodger", "Heads up, Vesk! Three more bots coming in over the crates.")
	await _wait(1.4)
	get_tree().paused = true
	await _shot("hud")
	get_tree().paused = false
	hud.set_boss("", 0.0)
	m.open_pause(); await _wait(1.0); await _shot("pause")
	m._open_settings(); await _wait(0.8)
	var tabs: Array = m.tab_ids.duplicate()
	if tabs.is_empty(): await _shot("settings")
	for t in tabs:
		m._show_tab(t); await _wait(0.5); await _shot("settings_" + str(t))
	m._close_settings(); await _wait(0.5)
	m._open_moves(); await _wait(0.8); await _shot("moves"); m._close_moves(); await _wait(0.5)
	m._open_progress(); await _wait(1.0); await _shot("progress"); m._close_progress(); await _wait(0.5)
	m.close_pause(); await _wait(0.8)
	var g := _shop()
	if g:
		g._open(0); await _wait(1.6); await _shot("shop")
		if OS.get_cmdline_user_args().has("--crisp337-motion"):   # 12 frames in a row: the shop ticker scrolling
			for i in 12:
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s_motion_%02d.png" % [out, i])
		g._close()
	print("[c337] done ", out)
	get_tree().quit()
