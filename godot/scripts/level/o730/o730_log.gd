extends Node
## `--o730-log` (test only): from the press of Continue / New Game, how long until the picture is the game's, and how many looks
## warm500 still had to draw then and 4 s later. Headless: `--title --auto-continue --warm500-sim=20 --o730-log` (each look takes 20 ms).
## `--o730-test`: presses the button again and Enter, Escape and the pad's A while the press is kept, and says PASS / FAIL (exit 1).
## `--o730-quit`: quits after that, or after New Game's loading screen is gone.
var W: Node
var M: Node
var t0 := 0
var shown := 0
var test := OS.get_cmdline_user_args().has("--o730-test")
var bad := 0
var _keys := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	t0 = Time.get_ticks_msec()
	print("[o730-log] pressed, %d looks waiting" % _left())

func _left() -> int:
	return (W._todo as Array).size() if is_instance_valid(W) and not W.is_queued_for_deletion() else 0

func ok(what: String, good: bool) -> void:
	if not good: bad += 1
	print("[o730-test] %s %s" % ["PASS" if good else "FAIL", what])

func _nag() -> void:
	var h := get_tree().root.get_node_or_null("O730")
	if h == null or not h.is_processing_input(): return
	_keys += 1
	if _keys % 5 != 0: return
	M._start(false)
	for k in [KEY_ENTER, KEY_ESCAPE, KEY_DOWN]:
		for down in [true, false]:
			var e := InputEventKey.new(); e.keycode = k; e.physical_keycode = k; e.pressed = down; Input.parse_input_event(e)
	for down in [true, false]:
		var b := InputEventJoypadButton.new(); b.button_index = JOY_BUTTON_A; b.pressed = down; Input.parse_input_event(b)
	if str(M.state) != "title" or not get_tree().paused: bad += 1; print("[o730-test] FAIL the title let go: '%s', paused %s" % [M.state, get_tree().paused])

func _process(_dt: float) -> void:
	var t := Time.get_ticks_msec()
	if test: _nag()
	if shown == 0:
		var cs: Node = Game.main.get_node_or_null("Cutscenes") if Game.main else null
		if t - t0 < 300 or get_tree().root.has_node("O730") or (M.title_root as Control).visible or cs != null and is_instance_valid(cs.get("loading")): return
		shown = t
		print("[o730-log] the game's picture %d ms after the press, %d looks left, warm-up %s" % [t - t0, _left(), "done" if not is_instance_valid(W) else "still going"])
	elif t - shown > 4000:
		print("[o730-log] 4 s later: %d looks left, warm-up %s" % [_left(), "done" if not is_instance_valid(W) else "still going"])
		if test:
			ok("pressed again and again while it waits (%d frames)" % _keys, _keys > 10)
			ok("no look left", _left() == 0)
			ok("in play", str(M.state) == "" and not get_tree().paused)
			ok("no loading screen left", get_tree().root.get_node_or_null("O730") == null)
			print("[o730-test] %s" % ("ALL PASS" if bad == 0 else "%d FAIL" % bad))
		if test or OS.get_cmdline_user_args().has("--o730-quit"): get_tree().quit(1 if bad else 0)
		queue_free()
