extends RefCounted
## o698 (2026-12-22): the longer warm-up (o631, o694) doesn't make the title or Continue slower (PC). `--no-o698` = as before.
##   look()   o631's share of the search has a walk of its own, a few ms a frame while the title is up, and starts once warm500's own
##            looks are being drawn. It was part of the 100 ms frames right after the build.
##   count()  how many looks to draw this frame. One, as before, while the last one took time (a first launch builds each shader).
##            Where the frames stay short (the shaders are on disk from an earlier launch) up to MOST, so the whole warm-up is over sooner.
## While Continue is under way (from the press until the level shows) o631's looks and the search wait. What is left after that
## goes on in play, one look every GAP frames, so that it is done before the late passes start (6 s).
static var ON := not OS.get_cmdline_user_args().has("--no-o698")
const FR := preload("res://scripts/level/flake265/flake265.gd")
const MOST := 4
const GAP := 2
const TITLE_US := 4000
const PLAY_US := 1500
const HOLD_MOST := 16
const HOLD_US := 120000
const HOLD_LOOK := 40000
var w: Node                # warm500
var busy := true           # still looking
var first := 0             # how many of warm500's own looks there are: they go first, and don't wait
var _drawn := 0
var _n := 1
var _last := 0
var _short := 0            # us, a frame that nothing held up
var _since := 0
var _bare := OS.get_cmdline_user_args().has("--no-title")      # tests: no title to hide behind, so as before

func _init(warm: Node) -> void:
	w = warm; first = w._todo.size()
	var hz := DisplayServer.screen_get_refresh_rate() if DisplayServer.get_name() != "headless" else 60.0
	_short = maxi(9000, int(1.25e6 / (hz if hz > 1.0 else 60.0)))

## "title", "hold" (o730: a press is kept behind the loading screen until this is done), "start" (Continue under way), "load" (a loading screen is up) or "play"
func _now() -> String:
	if _bare or Game.main == null: return "title"
	var m: Node = Game.main.get_node_or_null("Menus")
	if m == null: return "play"
	if str(m.get("state")) == "title": return "hold" if w.get_tree().root.has_node("O730") else "title"
	var cs: Node = Game.main.get_node_or_null("Cutscenes")
	if cs != null and cs.get("loading") != null and is_instance_valid(cs.get("loading")): return "load"
	var tr = m.get("title_root")
	if tr is Control and tr.visible or w.get_tree().root.has_node("Title416Cover"): return "start"
	return "play"

func count() -> int:
	var t := Time.get_ticks_usec(); var took := t - _last if _last > 0 else 1 << 30
	_last = t
	var at := _now()
	if at == "hold": _n = mini(_n + 2, HOLD_MOST) if took < HOLD_US else maxi(1, _n / 2)      # (only bulbs to keep moving)
	else: _n = mini(_n * 2, MOST) if at in ["title", "load"] and took < _short else 1
	var n := _n
	if _drawn < first: n = mini(n, first - _drawn)
	elif at == "start": n = 0
	elif at == "play":
		_since += 1
		if _since < GAP: n = 0
		else: _since = 0
	n = mini(n, w._todo.size())
	_drawn += n
	return n

func look(pop: Node) -> void:
	var stack: Array = [w.L.get_instance_id()]
	var t := Time.get_ticks_usec()
	while not stack.is_empty():
		var at := _now()
		if at == "start" or Time.get_ticks_usec() - t > (w.SLICE_US if _bare else (PLAY_US if at == "play" else (HOLD_LOOK if at == "hold" else TITLE_US))):
			w._us += Time.get_ticks_usec() - t
			if not await FR.frame(w): return
			t = Time.get_ticks_usec()
			continue
		for i in 8:
			if stack.is_empty(): break
			var n := instance_from_id(stack.pop_back()) as Node
			if n == null or n.name == "SkyWorld": continue
			if n is GeometryInstance3D: w._o631.piece(w, n, pop)
			for c in n.get_children(): stack.append(c.get_instance_id())
	w._us += Time.get_ticks_usec() - t
	await w._o631.last(w)
	busy = false
