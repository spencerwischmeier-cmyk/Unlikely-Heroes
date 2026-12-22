extends Node
## o698 probe (test-only, an autoload from override.cfg): launch -> title, the title's frames while the warm-up runs, Continue -> control.
##   --o698-wait=<s>   how long after the title shows Continue is pressed (default 1); "done" = when the warm-up is over
##   needs --save=<scratch>, not --no-title. The level itself isn't drawn (root.disable_3d), so that frames are short enough to compare.
var _wait := 1.0
var _done := false
var _phase := 0
var _t := 0
var _title := 0
var _over := 0
var _last := 0
var _f: Array = []

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	if DisplayServer.get_name() != "headless": get_tree().root.disable_3d = true
	for a in OS.get_cmdline_user_args(): if a.begins_with("--o698-wait="): _done = a.ends_with("done"); _wait = 600.0 if _done else float(a.get_slice("=", 1))

func _say(what: String) -> void:
	var s := _f.duplicate(); s.sort()
	var n := s.size(); var sum := 0.0
	for x in s: sum += x
	print("[o698p] %s: %.0f ms, %d frames, median %.0f, worst %.0f, %d over 50 ms" % [what, sum, n, s[n / 2] if n else 0.0, s[-1] if n else 0.0, s.filter(func(x): return x > 50.0).size()])
	_f.clear()

func _process(_dt: float) -> void:
	var g: Node = get_node_or_null("/root/Game")
	if g == null or g.main == null or g.level == null: return
	var now := Time.get_ticks_usec()
	if _last > 0 and _phase > 0: _f.append((now - _last) / 1000.0)
	_last = now
	var m: Node = g.main.get_node_or_null("Menus")
	var w: Node = null
	for c in g.level.get_children(): if c.get_script() != null and String(c.get_script().resource_path).ends_with("warm500.gd"): w = c
	if _phase >= 1 and _over == 0 and w == null: _over = now; print("[o698p] warm-up over %.0f ms after the title showed%s" % [(now - _title) / 1000.0, "" if _phase == 1 else ", after the press"])
	match _phase:
		0:
			if m != null and str(m.get("state")) == "title": _phase = 1; _title = now; _t = now; print("[o698p] title at %d ms" % (now / 1000))
		1:
			if (now - _t) / 1e6 < _wait and not (_done and _over > 0 and now - _over > 500000): return
			_say("title before the press")
			var f := FileAccess.open(g.SAVE_PATH, FileAccess.WRITE)
			var cp: Vector3 = g.level.checkpoints[0].pos
			f.store_string(JSON.stringify({nuts = 100, unlocked = {}, collected = {}, completed = {}, level = "skyharbor", checkpoint = 0, checkpoint_pos = [cp.x, cp.y, cp.z]})); f.close()
			print("[o698p] pressed, %s looks left" % (str(w._todo.size()) if w != null else "no"))
			m._start(true); _phase = 2; _t = Time.get_ticks_usec(); _last = now
		2:
			var tr: Control = m.get("title_root")
			if tr.visible and tr.modulate.a > 0.98 or get_tree().root.has_node("Title416Cover") or g.input_locked: return
			_say("Continue to control"); _phase = 3; _t = now
		3:
			if now - _t < 4000000: return
			_say("first 4 s of play"); print("[o698p] %s looks left at the end" % (str(w._todo.size()) if w != null else "no")); _phase = 4; get_tree().quit()
