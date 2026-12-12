extends Node
## hurt298 logger (`--hurt298-log[=tag]`, `--hurt298-secs=N` prints the summary and quits): every hit Vesk takes and what told the
## player. Run it in a fight (story-auto, `--enemy-test=zone --story-from=<zone> --et-bot`, `--enemy-test=boss --et-bot`).
## Per hit (combat.hurt_player -> Game.player_hurt / player_hit_from), at the hit and over the next 0.6 s:
##   dmg / hull   cells lost (0 = the difficulty scale rounded it away) and the hull after, of max
##   src          where it came from (a Vector3 from the hit, else "none": no direction arrow) and whether that point was in the picture
##   snd          the "hurt" sound started, its level, and how many other sounds at least as loud were playing (masking)
##   grunt        a Vesk / Dodger hurt line started within 1.2 s (and whether a voice line was already talking: barks are skipped then)
##   vig ring     the screen-edge vignette (hud.vig_a) and the hull ring pop (hud.hull_pop)
##   shake rumble the shake setting and whether a camera shake was asked for; rumble (pad_watch, always on a pad)
##   stop         hit-stop running when the hit landed
## A hit is QUIET when the sound was masked or missing AND it came from off the picture with no arrow AND no grunt played: the
## only tell left is the ring, which the eye isn't on. Low hull: when the hull first reaches the low mark, which of the low tells
## ran (the vignette's low pulse, Dodger's low line / worried chirp, lines61's worry) and how long until KO or a heal.
## Prints "[hurt298]" rows and "[hurt298-sum]" lines.
var tag := "run"
var secs := 0.0
var t := 0.0
var hits: Array = []
var _pend: Array = []
var _from = null
var _from_t := -9.0
var _lines: Array = []     # [t, id]
var _last_stream: Resource = null
var low_runs: Array = []   # { t0, tells, end, how }
var _low = null
var _was_hull := -1

func _ready() -> void:
	process_priority = 260
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hurt298-log="): tag = a.substr(14)
		if a.begins_with("--hurt298-secs="): secs = float(a.substr(15))
	Game.player_hit_from.connect(func(p): _from = p; _from_t = t)
	Game.player_hurt.connect(_on_hurt)

var _sum_done := false
func _exit_tree() -> void:
	if not _sum_done: summary()

func _hud(k: String, d = 0.0):
	var h = Game.hud
	if h == null or not (k in h): return d
	return h.get(k)

func _on_hurt(hull: int) -> void:
	var c = Game.combat
	var mx: int = int(c.max_hull) if c else 8
	var e := { t = t, hull = hull, max = mx, dmg = (_was_hull - hull) if _was_hull >= 0 else -1, from = null, seen = false,
		snd = false, snd_db = -80.0, loud = 0, talking = false, grunt = "", vig = 0.0, ring = 0.0, shake = Game.shake_scale,
		stop = FX.hitstop > 0.0, low = hull <= _low_mark(mx) }
	e.talking = Snd.voice_player != null and Snd.voice_player.playing
	_pend.append(e)

func _low_mark(mx: int) -> int:
	return 2

func _process(dt: float) -> void:
	t += dt
	var c = Game.combat
	# voice line starts
	var vp: AudioStreamPlayer = Snd.voice_player
	if vp and vp.playing and vp.stream != _last_stream:
		_last_stream = vp.stream
		_lines.append([t, String(vp.stream.resource_path).get_file().get_basename()])
	if vp and not vp.playing: _last_stream = null
	for e in _pend.duplicate():
		if e.get("_s", false) == false:
			e._s = true
			if _from_t >= e.t - 0.02: e.from = _from
			# sounds: the hurt sound and what else is as loud
			var hurt_db := -80.0
			for p in Snd.pool:
				if p.playing and String(p.get_meta("n", "")) == "hurt" and p.get_playback_position() < 0.2: hurt_db = maxf(hurt_db, p.volume_db)
			e.snd = hurt_db > -79.0; e.snd_db = hurt_db
			var loud := 0
			var pl: Node3D = Game.player
			for p in Snd.pool:
				if p.playing and String(p.get_meta("n", "")) != "hurt" and p.volume_db >= hurt_db - 3.0: loud += 1
			for p in Snd.pool3:
				if p.playing and pl and p.global_position.distance_to(pl.global_position) < 12.0 and p.volume_db >= hurt_db - 3.0: loud += 1
			e.loud = loud
			e.vig = float(_hud("vig_a")); e.ring = float(_hud("hull_pop"))
			var cam := get_viewport().get_camera_3d()
			if e.from is Vector3 and cam:
				var fp: Vector3 = e.from + Vector3(0, 0.6, 0)
				e.seen = not cam.is_position_behind(fp) and Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size).has_point(cam.unproject_position(fp))
		if t - e.t >= 1.2:
			for l in _lines:
				if l[0] >= e.t - 0.05 and l[0] <= e.t + 1.2 and (String(l[1]).contains("hurt") or String(l[1]).contains("low") or String(l[1]).contains("worr")):
					e.grunt = l[1]
			_finish(e)
			_pend.erase(e)
	# low hull runs
	if c:
		var h: int = int(c.hull)
		if _low == null and h > 0 and h <= _low_mark(int(c.max_hull)) and _was_hull > h:
			_low = { t0 = t, tells = {}, end = -1.0, how = "" }
		if _low != null:
			if float(_hud("low_t")) > 0.0 and h <= 2: _low.tells["pulse"] = true
			for l in _lines:
				if l[0] >= _low.t0 - 0.05:
					var id := String(l[1])
					if id.begins_with("dodger_low"): _low.tells["dodger_low"] = true
					elif id.contains("worr") or id.contains("low"): _low.tells[id] = true
			if h <= 0 or h > _low_mark(int(c.max_hull)):
				_low.end = t; _low.how = "KO" if h <= 0 else "healed"
				low_runs.append(_low); _low = null
		_was_hull = h
	if secs > 0.0 and t >= secs and secs < 1e8:
		secs = 1e9
		summary()
		get_tree().quit()

func _finish(e: Dictionary) -> void:
	var off: bool = not (e.from is Vector3)     # (an off-picture hit with a point still gets the red arrow)
	var masked: bool = not e.snd or e.loud >= 3
	e.quiet = masked and off and e.grunt == ""
	hits.append(e)
	print("[hurt298] %s t=%.1f dmg %d hull %d/%d src %s seen %s snd %s (%.0f dB, %d as loud) talking %s grunt %s vig %.2f ring %.2f shake %.1f stop %s%s%s" % [
		tag, e.t, e.dmg, e.hull, e.max, "pt" if e.from is Vector3 else "none", e.seen, e.snd, e.snd_db, e.loud, e.talking, e.grunt if e.grunt != "" else "-",
		e.vig, e.ring, e.shake, e.stop, " LOW" if e.low else "", " QUIET" if e.quiet else ""])

func summary() -> void:
	_sum_done = true
	for e in _pend: _finish(e)
	_pend.clear()
	if _low != null: _low.end = t; _low.how = "run ended"; low_runs.append(_low); _low = null
	var n := hits.size()
	var q := hits.filter(func(e): return e.quiet).size()
	var none := hits.filter(func(e): return not (e.from is Vector3)).size()
	var off := hits.filter(func(e): return e.from is Vector3 and not e.seen).size()
	var nosnd := hits.filter(func(e): return not e.snd).size()
	var masked := hits.filter(func(e): return e.snd and e.loud >= 3).size()
	var gr := hits.filter(func(e): return e.grunt != "").size()
	var talk := hits.filter(func(e): return e.talking).size()
	var zero := hits.filter(func(e): return e.dmg == 0).size()
	var stop := hits.filter(func(e): return e.stop).size()
	print("[hurt298-sum] %s hits %d | quiet (no clear tell) %d | no source point %d, source off-screen %d | hurt sound missing %d, masked %d | grunt/line %d, voice busy at the hit %d | 0-damage hits %d | in hit-stop %d" % [tag, n, q, none, off, nosnd, masked, gr, talk, zero, stop])
	for r in low_runs:
		print("[hurt298-sum] %s low hull at t=%.1f for %.1f s (%s): tells %s" % [tag, r.t0, r.end - r.t0, r.how, r.tells.keys()])
