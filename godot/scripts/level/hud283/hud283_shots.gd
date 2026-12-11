extends Node
## hud283 stills (`--hud283-shots=<dir>`, xvfb compat, with --no-title --no-cutscenes --no-bots --at=plaza; run once
## more with --no-hud283 for the before set): the HUD's top-left at two moments the logger flagged, cropped:
##   <dir>/<tag>_card.png   a new objective's card open while Dodger's ping meter is up
##   <dir>/<tag>_low.png    hull at 2 (REPAIR! badge) with the objective chip
## tag = after / before. Then quits.
var dir := ""
var tag := "after"
var t := 0.0
var step := 0
var _dp: Node = null
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 50       # before hud283 (100): the meter is forced up here, hud283 may then hold it back
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hud283-shots="): dir = a.get_slice("=", 1)
		if a == "--no-hud283": tag = "before"
func _process(dt: float) -> void:
	t += dt
	var h = Game.hud
	if h == null: return
	if _dp == null and Game.main:
		for n in Game.main.get_children():
			if n.get_script() and String(n.get_script().resource_path).ends_with("dodger_ping.gd"): _dp = n
	if _dp: _dp.pip_a = 1.0; _dp.ui.queue_redraw()
	if step == 0 and t > 6.0:
		Game.objective_set.emit("hud283", "Cross the Freight Gangway east to the Cargo Docks"); step = 1; t = 6.0
	elif step == 1 and t > 7.0:
		_shot("card"); step = 2
	elif step == 2:
		h.obj_t = 9.0; h.obj_k = 1.0
		h.combat.hull_changed.emit(2, false); step = 3; t = 7.0
	elif step == 3 and t > 8.5:
		h.obj_k = 1.0
		_shot("low"); step = 4
	elif step == 4 and t > 9.0: get_tree().quit()
	if step >= 3: h.obj_k = 1.0
func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img = img.get_region(Rect2i(0, 0, mini(760, img.get_width()), mini(260, img.get_height())))
	img.save_png("%s/%s_%s.png" % [dir, tag, n])
	print("[hud283] shot %s/%s_%s.png" % [dir, tag, n])
