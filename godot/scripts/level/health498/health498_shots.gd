extends Node
## health498 stills (dev, `--health498-shots=<dir>`, xvfb compat, with --quality=phone --no-title --no-cutscenes --no-bots
## --at=plaza): full frames at the phone HUD moments hud283 flagged, then quits.
##   <dir>/report.png   the objective chip, the Ping meter (forced up) and an area-report card together
##   <dir>/subs.png     a long two-line subtitle with the weapon medallion (subs_short.png: the short line hud283 flagged)
var dir := ""
var t := 0.0
var step := 0
var _dp: Node = null
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 50
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--health498-shots="): dir = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(dir)
func _process(dt: float) -> void:
	t += dt
	var h = Game.hud
	if h == null: return
	if _dp == null and Game.main:
		for n in Game.main.get_children():
			if n.get_script() and String(n.get_script().resource_path).ends_with("dodger_ping.gd"): _dp = n
	if _dp: _dp.pip_a = 1.0; _dp.ui.queue_redraw()
	if step == 0 and t > 6.0:
		Game.objective_set.emit("health498", "Cross the Freight Gangway east to the Cargo Docks"); step = 1; t = 6.0
	elif step == 1 and t > 10.0:
		h.obj_t = 9.0; h.obj_k = 1.0
		h.res = { name = "DOCK PLAZA", kills = 11, hits = 2, secs = 28.4, nuts = 215 }
		h.res_len = 6.0; h.res_t = 6.0; h.res_wait = 0.0
		step = 2; t = 10.0
	elif step == 2 and t > 11.5:
		_shot("report"); step = 3
	elif step == 3 and t > 12.0:
		h.res_t = 0.0
		h._subtitle("health498", "dodger", "Unit Seven, the magnet box is live! Hit it while the crane swings over the blue ring, then get clear of the drop!")
		step = 4; t = 12.0
	elif step == 4 and t > 13.0:
		_shot("subs"); step = 5
	elif step == 5 and t > 14.0:
		h._subtitle("health498b", "dodger", "Vesk! Big rolling thing! Behind you! RUN!")
		step = 6; t = 14.0
	elif step == 6 and t > 14.6:
		_shot("subs_short"); step = 7
	elif step == 7 and t > 15.0: get_tree().quit()
	if step >= 1 and step <= 2: h.obj_k = 1.0
func _shot(n: String) -> void:
	# the HUD's drawn rects at this moment (hud283's logger, `--hud283-log`), and which pairs cross by its 12 % rule
	var lg: Node = get_tree().root.find_child("Hud283Log", true, false)
	if lg:
		var els: Dictionary = lg._els()
		var ks := els.keys(); ks.sort()
		for k in ks: print("[health498] %s rect %-16s %s" % [n, k, str((els[k] as Rect2).position.round()) + " " + str((els[k] as Rect2).size.round())])
		for i in ks.size():
			for j in range(i + 1, ks.size()):
				var ra: Rect2 = els[ks[i]]; var rb: Rect2 = els[ks[j]]
				var ix := ra.intersection(rb)
				if ix.has_area(): print("[health498] %s touch %s + %s: %.0f px2 (%.0f %% of the smaller)" % [n, ks[i], ks[j], ix.get_area(), 100.0 * ix.get_area() / maxf(1.0, minf(ra.get_area(), rb.get_area()))])
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(dir.path_join(n + ".png"))
	print("[health498] shot %s %s" % [n, str(img.get_size())])
