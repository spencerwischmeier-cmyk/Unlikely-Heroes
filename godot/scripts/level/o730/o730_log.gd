extends Node
## `--o730-log` (test only): from the press of Continue / New Game, how long until the picture is the game's, and how many looks
## warm500 still had to draw then and 4 s later. Headless: `--title --auto-continue --warm500-sim=20 --o730-log` (each look takes 20 ms).
## `--o730-quit`: quits after that, or after New Game's loading screen is gone.
var W: Node
var M: Node
var t0 := 0
var shown := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	t0 = Time.get_ticks_msec()
	print("[o730-log] pressed, %d looks waiting" % _left())

func _left() -> int:
	return (W._todo as Array).size() if is_instance_valid(W) and not W.is_queued_for_deletion() else 0

func _process(_dt: float) -> void:
	var t := Time.get_ticks_msec()
	if shown == 0:
		var cs: Node = Game.main.get_node_or_null("Cutscenes") if Game.main else null
		if t - t0 < 300 or get_tree().root.has_node("O730") or (M.title_root as Control).visible or cs != null and is_instance_valid(cs.get("loading")): return
		shown = t
		print("[o730-log] the game's picture %d ms after the press, %d looks left, warm-up %s" % [t - t0, _left(), "done" if not is_instance_valid(W) else "still going"])
	elif t - shown > 4000:
		print("[o730-log] 4 s later: %d looks left, warm-up %s" % [_left(), "done" if not is_instance_valid(W) else "still going"])
		if OS.get_cmdline_user_args().has("--o730-quit"): get_tree().quit()
		queue_free()
