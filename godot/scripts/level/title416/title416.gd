extends RefCounted
## title416 (H216): the title screen to the first frame of control as one smooth move. `--no-title416` turns it off.
## Measured before (report: /mnt/project-files/manager/title416/): on Continue the view cut in one frame from the title
## fly-over to the gameplay camera while the title words were still on screen (boot299 holds the title over the level's
## first-tick builds, so the new view, the settling level and a half-built HUD showed through the title for 0.4-2 s);
## the HUD popped on in pieces on that same frame; New Game played the area theme for the ~13 s under the intro's loading
## screen between the title theme and the intro cue (three tracks in a row); the HUD popped on again as the intro ended.
## The fix uses what is there:
##  - press(): the title camera's last view is kept on a still camera for the dip, so the cut is never seen.
##  - started(): a black cover fades in over DIP while the old code runs as before (no wait added before control: the
##    press does its work at once, as before), the camera cuts under it, and the HUD waits at alpha 0.
##    The cover lifts when the title would have faded (boot299's hold done, or at once without it) and the HUD fades in
##    behind it. When the intro's loading screen comes up the cover hands over to it instead.
##  - New Game with the intro: the title already dissolves into the intro's loading screen (no cover there); the title
##    theme now carries on under the loading screen until the intro's own cue.
##  - The intro's end: the HUD fades in as the letterbox opens instead of popping on.
## Shared edits: two hook lines in menus._start (press at the top, started at the end).
const O1073 := preload("res://scripts/level/o1073/o1073.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-title416")
const DIP := 0.22         # s, title -> black
const REVEAL := 0.45      # s, black -> level
const HUD_IN := 0.55      # s, HUD alpha 0 -> 1 when ui125 (which owns the HUD alpha) is not running
const HUD_AFTER_CUT := 0.35   # s after the intro hands back before the HUD starts to fade in
const MIN_BLACK := 0.08   # s fully black before the reveal can start

static var _xf := Transform3D.IDENTITY
static var _fov := 60.0
static var _had := false
static var _busy := false   # a dip is running (Continue emits a "finished" for the intro it never plays)
static var log_on: bool = Array(OS.get_cmdline_user_args()).any(func(a): return a.begins_with("--title416-log"))

static func _log(s: String) -> void:
	if log_on: print("[title416] %s t=%d ms" % [s, Time.get_ticks_msec()])

## menus._start, first line: remember where the title camera is looking.
static func press(m: Node) -> void:
	_had = false
	preload("res://scripts/level/fix495/fix495.gd").hold_hud(false)
	if not ON: return
	_busy = true   # (_start's _release_intro emits the intro's "finished" before started() runs)
	var tc = m.get("title_cam")
	if is_instance_valid(tc) and tc is Camera3D and tc.is_inside_tree():
		_xf = (tc as Camera3D).global_transform; _fov = (tc as Camera3D).fov; _had = true

## menus._start, last line: the dip, the hand-over and the HUD fade.
static func started(m: Node, cont: bool) -> void:
	if not ON or not _had: _busy = false; return
	_had = false
	await _run(m, cont)
	_busy = false

static func _run(m: Node, cont: bool) -> void:
	var tree := m.get_tree()
	var game_cam: Camera3D = Game.cam.camera if Game.cam and "camera" in Game.cam else null
	var music_new := false
	if not cont:
		var cs: Node = Game.main.get_node_or_null("Cutscenes")
		if cs and (str(cs.get("playing")) == "intro" or cs.get("loading") != null):
			# the intro takes over the music with its own cue: until then the title theme carries on
			Snd.music_name = "title"; Snd.adaptive = false; Snd.set_track("title", 0.3); music_new = true
	if music_new:
		# the intro's loading screen already dissolves in over the title: nothing to cover
		_log("press new: title theme carries on into the intro, the loading screen covers the cut")
		return
	# the still title view, current until the cover is black
	var hold := Camera3D.new(); hold.fov = _fov; hold.far = 2500; hold.process_mode = Node.PROCESS_MODE_ALWAYS
	Game.main.add_child(hold); hold.global_transform = _xf; hold.current = true
	# the cover, over the menus (90) and under the loading screen (120)
	var layer := CanvasLayer.new(); layer.layer = 110; layer.process_mode = Node.PROCESS_MODE_ALWAYS; layer.name = "Title416Cover"
	var cover := ColorRect.new(); cover.color = Color(0, 0, 0, 1); cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.mouse_filter = Control.MOUSE_FILTER_IGNORE; cover.modulate.a = 0.0
	layer.add_child(cover); tree.root.add_child(layer)
	var hud_was: bool = Game.hud != null and Game.hud.visible
	_hud_hide()
	_log("press %s" % ("continue" if cont else "new"))
	var clock := O1073.new()      # o1073: the dip and the reveal by the wall clock
	var t := 0.0
	while t < DIP:
		await tree.process_frame
		t += clock.step(tree)
		cover.modulate.a = clampf(t / DIP, 0.0, 1.0)
	cover.modulate.a = 1.0
	await tree.process_frame
	if is_instance_valid(hold):
		if is_instance_valid(game_cam) and hold.current: game_cam.current = true
		hold.queue_free()
	_log("black, camera cut")
	if cont: O1073.black()
	if not is_instance_valid(m):   # (menus freed by a Quit to Title / reload mid-move: nothing left to reveal)
		if is_instance_valid(layer): layer.queue_free()
		return
	# hold black until the title would have gone (boot299's hold) or the loading screen covers
	var tr: Control = m.get("title_root")
	var black := 0.0
	while true:
		await tree.process_frame
		black += clock.step(tree)
		if not is_instance_valid(layer): return
		var ls := _loading()
		if ls != null:
			while is_instance_valid(ls) and not ls.call("covering"): await tree.process_frame
			_log("handed to the loading screen")
			layer.queue_free(); return
		if not is_instance_valid(m) or str(m.get("state")) == "title":   # (back on the title: nothing to reveal)
			layer.queue_free(); return
		var gone: bool = not is_instance_valid(tr) or not tr.visible or tr.modulate.a < 0.98
		if gone and black >= MIN_BLACK and not (cont and clock.building()): break
		if black > 4.0: break   # (never hold black past boot299's own cap)
	var cs2: Node = Game.main.get_node_or_null("Cutscenes")
	var cut_on: bool = cs2 != null and str(cs2.get("playing")) not in ["", "<null>"]
	_log("reveal (cutscene %s)" % cut_on)
	t = 0.0
	var shown := false
	while t < REVEAL:
		await tree.process_frame
		if not is_instance_valid(layer): return
		t += clock.step(tree)
		cover.modulate.a = 1.0 - clampf(t / REVEAL, 0.0, 1.0)
		if not shown and t >= REVEAL * 0.6 and hud_was: shown = true; _hud_show()
	layer.queue_free()
	if not shown and hud_was: _hud_show()
	_log("revealed")

## ui125 owns the HUD root's alpha (it eases it to 1 every frame, to 0 under menus), so the HUD is held hidden and
## then shown at alpha 0 for ui125 to fade in (its own rate, ~0.17 s), or faded here when ui125 is not running.
static func _ui125() -> Node:
	if Game.main == null: return null
	for c in Game.main.get_children():
		var sc: Script = c.get_script()
		if sc and sc.resource_path.ends_with("systems/ui125.gd") and "hud_a" in c: return c
	return null

static func _hud_hide() -> void:
	if Game.hud:
		if Game.hud.visible: preload("res://scripts/level/fix495/fix495.gd").hold_hud(true)   # fix495
		Game.hud.visible = false

static func _hud_show() -> void:
	if Game.hud == null: return
	var cs: Node = Game.main.get_node_or_null("Cutscenes") if Game.main else null
	if cs and str(cs.get("playing")) not in ["", "<null>"]: return   # (a cutscene shows it when it ends)
	Game.hud.visible = true; preload("res://scripts/level/fix495/fix495.gd").hold_hud(false)
	var u := _ui125()
	var r: CanvasItem = Game.hud.root if "root" in Game.hud and Game.hud.root is CanvasItem else null
	if r == null: return
	r.modulate.a = 0.0
	if u: u.set("hud_a", 0.0); return
	var tw := r.create_tween(); tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(r, "modulate:a", 1.0, HUD_IN)

static func _loading() -> Node:
	var cs: Node = Game.main.get_node_or_null("Cutscenes") if Game.main else null
	var ls = cs.get("loading") if cs else null
	return ls if is_instance_valid(ls) and ls is Node and ls.has_method("covering") else null

## the intro hands back: the HUD fades in as the letterbox opens (the cutscene shows it at once)
static func on_cut_done(id: String) -> void:
	if not ON or id != "intro" or _busy: return
	var mn: Node = Game.main.get_node_or_null("Menus") if Game.main else null
	if mn and str(mn.get("state")) == "title": return   # (a Continue: the held intro is let go unplayed)
	if Game.hud == null or not Game.hud.visible: return
	_hud_hide()
	Game.get_tree().create_timer(HUD_AFTER_CUT, true, false, true).timeout.connect(_hud_show)
	_log("intro done: HUD fades in")
