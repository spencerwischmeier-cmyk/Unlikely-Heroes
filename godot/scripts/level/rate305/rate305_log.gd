extends Node
## rate305 logger (`--rate305-log[=tag]`, `--rate305-secs=N`): every Dodger rating pop, combo count and
## chain bonus, with what actually happened. Per kill: what killed it (the call stack of the killing blow,
## from Game.bot_hit / Game.bot_killed), Vesk in the air at the blow and at the death, his distance at the
## blow and at the death, hull lost in the 3 s before, the fight zone. Per combo: length, how it ended
## (timer, paused, cutscene/locked, zone change), whether the meter could be seen. Per rating: the number,
## the tags, the kills it rated, whether a voice line (and which) was playing, whether it stacked on
## another pop. Lines: [rate305-kill] [rate305-rate] [rate305-combo] [rate305-bonus] [rate305-sum].

var tag := ""
var secs := 0.0
var t := 0.0              # game time (not while paused)
var wall := 0.0
var dg: Node = null
var hits := {}            # bot instance id -> {t, why, air, from}
var hurts: Array = []     # [t, cells lost, hull]
var last_hull := -1
var kills: Array = []
var rates: Array = []
var combos: Array = []
var cur := {}             # the live combo
var last_combo := 0
var last_ct := 0.0
var last_pop_t := 0.0
var last_bonus_t := 0.0
var paused_ticks := 0
var locked_ticks := 0
var line_id := ""
var line_t := -99.0
var zone := ""

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rate305-log="): tag = a.split("=")[1]
		if a.begins_with("--rate305-secs="): secs = float(a.split("=")[1])
	Game.bot_hit.connect(_on_hit)
	Game.bot_killed.connect(_on_kill)
	Game.player_hurt.connect(_on_hurt)
	Game.zone_entered.connect(func(id): zone = id)
	Game.zone_cleared.connect(func(id): print("[rate305-zone] t %.1f cleared %s combo %d" % [t, id, _combo()]))
	Snd.line_started.connect(func(id, _who, _txt): line_id = str(id); line_t = t)
	print("[rate305] logger on tag=%s" % tag)

func _combo() -> int:
	return int(dg.get("combo")) if dg else 0

func _vesk_air() -> bool:
	var pl := Game.player
	if pl == null: return false
	return not pl.is_on_floor() and pl.get("riding") != true

static func _why() -> String:
	var parts: Array = []
	for f in get_stack().slice(2, 12):
		var src := str(f.source).get_file().get_basename()
		if src in ["rate305_log", "game"]: continue
		parts.append("%s.%s" % [src, f.function])
	return ">".join(parts)

func _on_hit(bot: Node, amount: float) -> void:
	if bot == null: return
	var pl := Game.player
	hits[bot.get_instance_id()] = {t = t, why = _why(), air = _vesk_air(), from = pl.global_position if pl else Vector3.ZERO, amt = amount}

func _on_hurt(hull: int) -> void:
	var lost := (last_hull - hull) if last_hull >= 0 else 0
	hurts.append([t, lost, hull])
	last_hull = hull

func _lost_since(t0: float) -> int:
	var n := 0
	for h in hurts: if h[0] >= t0: n += maxi(0, h[1])
	return n

func _on_kill(bot: Node, pos: Vector3, kind: String) -> void:
	if dg == null: dg = Game.main.get_node_or_null("Dodger") if Game.main else null
	var pl := Game.player
	var id := bot.get_instance_id() if bot else 0
	var h: Dictionary = hits.get(id, {})
	var hp: float = float(bot.get("hp")) if bot and bot.get("hp") != null else 0.0
	var why := _why()
	var blow_dt := t - float(h.get("t", -99.0))
	var k := {t = t, kind = kind, zone = zone, why = why, hit_why = h.get("why", ""), blow_dt = blow_dt, hp = hp,
		air_now = _vesk_air(), air_blow = h.get("air", false), dist_now = pl.global_position.distance_to(pos) if pl else 0.0,
		dist_blow = (h.get("from", pos) as Vector3).distance_to(pos) if h.has("from") else -1.0,
		lost3 = _lost_since(t - 3.0), combo = _combo(), state = str(dg.get("state")) if dg else "?",
		death_mode = str(bot.get("death_mode")) if bot and bot.get("death_mode") != null else "",
		returned = bot.has_meta("returned_to_sender") if bot else false, locked = Game.input_locked, sd = bot.has_meta(&"self_destruct") if bot else false}
	kills.append(k)
	print("[rate305-kill] t %.2f zone %s kind %s combo %d hp %.1f blow_dt %.2f air_blow %s air_now %s dist_blow %.1f dist_now %.1f lost3 %d mode %s ret %s sd %s locked %s why %s | hit %s" % [
		t, zone, kind, k.combo, hp, blow_dt, k.air_blow, k.air_now, k.dist_blow, k.dist_now, k.lost3, k.death_mode, k.returned, k.sd, k.locked, why, k.hit_why])
	if bot: hits.erase(id)

func _process(dt: float) -> void:
	wall += dt
	var paused := get_tree().paused
	if not paused: t += dt
	if dg == null and Game.main: dg = Game.main.get_node_or_null("Dodger")
	if Game.combat and last_hull < 0 and Game.combat.get("hull") != null: last_hull = int(Game.combat.get("hull"))
	if dg:
		var c := int(dg.get("combo")); var ct := float(dg.get("combo_t"))
		if paused and absf(ct - last_ct) > 0.0001 and c > 0: paused_ticks += 1
		if c > 0 and Game.input_locked: locked_ticks += 1
		if c > 0 and cur.is_empty(): cur = {start = t, zone = zone, peak = c, kills = 0, locked = false, paused = false, seen = false}
		if not cur.is_empty():
			cur.peak = maxi(int(cur.peak), c)
			if Game.input_locked: cur.locked = true
			if paused: cur.paused = true
			if c >= 2 and not Game.input_locked: cur.seen = true
		if c == 0 and last_combo > 0:
			var why := "timer"
			if paused: why = "paused"
			elif Game.input_locked: why = "locked"
			var e := {len = last_combo, why = why, zone0 = cur.get("zone", ""), zone1 = zone, dur = t - float(cur.get("start", t)), locked_during = cur.get("locked", false), seen = cur.get("seen", false), quiet = t - _last_kill_t()}
			combos.append(e)
			print("[rate305-combo] t %.2f len %d ended %s zone %s->%s dur %.1f locked_during %s meter_seen %s since_last_kill %.2f" % [t, e.len, why, e.zone0, e.zone1, e.dur, e.locked_during, e.seen, e.quiet])
			cur = {}
		elif c < last_combo and c > 0:
			print("[rate305-combo] t %.2f restart %d -> %d (kill after the window)" % [t, last_combo, c])
		last_combo = c; last_ct = ct
		var pt := float(dg.get("pop_t"))
		if pt > last_pop_t + 0.5:
			var lbl: Label = dg.get("pop_label"); var sub: Label = dg.get("pop_sub")
			var vp = Snd.get("voice_player")
			var voice: bool = vp != null and vp.playing
			var rated: Array = kills.filter(func(k): return t - float(k.t) < 0.6)
			var r := {t = t, score = lbl.text, tags = sub.text, zone = zone, voice = voice, line = line_id if t - line_t < 12.0 else "", stacked = last_pop_t > 0.4,
				locked = Game.input_locked, n = rated.size(), lost3 = _lost_since(t - 3.0),
				whys = rated.map(func(k): return _short(str(k.hit_why) if str(k.hit_why) != "" else str(k.why))),
				selfk = rated.filter(func(k): return bool(k.sd)).size(), dists = rated.map(func(k): return "%.0f/%.0f" % [k.dist_blow, k.dist_now]),
				airs = rated.map(func(k): return "%s/%s" % [k.air_blow, k.air_now])}
			rates.append(r)
			print("[rate305-rate] t %.2f score %s tags '%s' zone %s n %d lost3 %d voice %s line %s stacked %s locked %s self %d whys %s dists %s airs %s" % [
				t, r.score, r.tags, zone, r.n, r.lost3, voice, r.line, r.stacked, r.locked, r.selfk, r.whys, r.dists, r.airs])
		last_pop_t = pt
		var bt := float(dg.get("bonus_t"))
		if bt > last_bonus_t + 0.5:
			var bl: Label = dg.get("bonus_label")
			print("[rate305-bonus] t %.2f '%s' locked %s cutscene %s" % [t, bl.text, Game.input_locked, Game.get("cutscene_playing")])
		last_bonus_t = bt
	if secs > 0.0 and wall >= secs:
		_sum(); get_tree().quit()

func _last_kill_t() -> float:
	return float(kills[-1].t) if kills.size() > 0 else -99.0

static func _short(w: String) -> String:
	var p := w.split(">")
	var keep: Array = []
	for s in p:
		if s.begins_with("enemy") or s.begins_with("hit_react.") or s.begins_with("cranebot"): continue
		keep.append(s)
		if keep.size() >= 2: break
	return "<".join(keep)

func _exit_tree() -> void:
	_sum()

var _summed := false
func _sum() -> void:
	if _summed: return
	_summed = true
	var self_k := kills.filter(func(k): return bool(k.sd)).size()
	print("[rate305-sum] kills %d (self-destructs %d) rates %d combos %d (len>=3 %d) paused_ticks %d locked_ticks %d" % [
		kills.size(), self_k, rates.size(), combos.size(), combos.filter(func(c): return int(c.len) >= 3).size(), paused_ticks, locked_ticks])
