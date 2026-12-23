extends Node
## Teaching director: first-time hints (move hints, weapon tricks, Dodger Ping, hazards, side-job intros,
## Gizmart restock notes, the Patch Drone tip...) go through here instead of straight to the HUD, so a new
## player is never buried in them:
##   - at most one teaching moment on screen at a time, with a gap after it (GAP s; story-critical ones less)
##   - never while input is locked, a cutscene plays, the game is paused or a hard fight beat is on
##     (a story fight with waves still to come or 2+ bots up, a boss, a set piece), unless the hint is
##     marked fight_ok (it is about that fight)
##   - it waits for a quiet voice channel, so a hint does not talk over a story line
##   - priority: lower `prio` first (0 story-critical, 1 core, 2 tips, 3 notes); a hint can expire (`ttl`)
##     when it only makes sense right now (a move hint fires again the next time the move happens)
##   - "shown" is remembered in the save (Game.data.collected["hint:<key>"]) once it is actually shown
## API (static, safe to call before the node exists):
##   Teach.request(key, fn, opts)  queue a moment; fn shows it (may return its on-screen seconds).
##                                 opts: prio, ttl, dur, fight_ok, talk_ok (a short visual card that need
##                                 not wait for the cast to stop talking), persist (default true)
##   Teach.note(key, dur)          a teaching moment some system showed itself (spaces the next ones)
##   Teach.seen(key) / Teach.mark(key)   the saved "already taught" flag
##   Teach.on()                    false with --no-teach-director (everything shows at once, as before)
## Flags: `--no-teach-director` (off: hints show immediately, the old way),
##   `--teach-log` (records every toast, voice line, subtitle, banner, objective and teaching float with game
##   time and zone; prints a timeline and per-minute counts at the end and writes user://teach_log_<save name>.txt),
##   `--teach-pace` (with --story-auto: a slower autoplayer that lingers in each zone and "walks" between
##   them, so the log has a first-playthrough rhythm; Vesk is invulnerable), `--teach-dump` (prints the
##   queue as it changes).

const GAP := 9.0                     # quiet seconds after a teaching moment before the next one
const GAP_STORY := 3.0               # ...for prio 0
const VOICE_WAIT_MAX := 25.0         # a hint waits this long at most for the voice channel to go quiet

static var inst: Node = null
static var showing_essential := false   # hud93: the moment being shown is fight_ok (about this fight), so it may show mid-combat
static var _args := OS.get_cmdline_user_args()
var off := _args.has("--no-teach-director")
var log_on := _args.has("--teach-log")
var pace := _args.has("--teach-pace")
var dump := _args.has("--teach-dump")

var t := 0.0
var queue: Array = []                # { key, fn, prio, ttl, dur, fight_ok, persist, born }
var on_until := -100.0               # the current teaching moment is on screen until then
var shown_log: Array = []            # [t, key] (tests and the log)
var _in_show := false                # (log) a moment is being shown through request()

func _ready() -> void:
	inst = self
	process_mode = Node.PROCESS_MODE_ALWAYS
	Snd.line_started.connect(func(_id, sp, _t): _speaker = str(sp))
	if log_on: _log_setup.call_deferred()

func _exit_tree() -> void:
	if log_on: _report()
	if inst == self: inst = null

# ---------------------------------------------------------------- API
static func on() -> bool:
	return inst != null and not inst.off

static func seen(key: String) -> bool:
	return Game.data.collected.get("hint:" + key, false)

static func mark(key: String) -> void:
	Game.data.collected["hint:" + key] = true

## Queue a teaching moment. With the director off (or not built yet) it shows at once.
static func request(key: String, fn: Callable, opts := {}) -> void:
	if not on():
		if opts.get("persist", true): mark(key)
		if inst: inst._in_show = true
		var r = fn.call()
		if inst:
			if inst.log_on: inst._log_poll()
			inst._in_show = false
			inst._shown(key, r, opts, true)
		return
	inst._push(key, fn, opts)

## A teaching moment shown by its own system (e.g. Dodger's first "how to beat it" callout).
static func note(key: String, dur := 4.0) -> void:
	if inst == null: return
	inst.on_until = maxf(inst.on_until, inst.t + dur)
	if inst.log_on: inst._ev("teach", "(noted) " + key, "")

# ---------------------------------------------------------------- the queue
func _push(key: String, fn: Callable, opts: Dictionary) -> void:
	for q in queue:
		if q.key == key:
			q.fn = fn                 # the newest call wins (fresh button names); it keeps its place in line
			return
	if opts.get("persist", true) and seen(key): return
	queue.append({ key = key, fn = fn, prio = int(opts.get("prio", 2)), ttl = float(opts.get("ttl", INF)),
		dur = float(opts.get("dur", 4.0)), fight_ok = bool(opts.get("fight_ok", false)), talk_ok = bool(opts.get("talk_ok", false)),
		persist = bool(opts.get("persist", true)), born = t })
	if dump: print("[teach] queued %s (prio %d, %d waiting)" % [key, int(opts.get("prio", 2)), queue.size()])

func _process(dt: float) -> void:
	if get_tree().paused: return
	t += dt
	if pace: _pace()
	if log_on: _log_poll(); _log_end(dt)
	if off or queue.is_empty(): return
	# drop expired ones
	queue = queue.filter(func(q): return t - float(q.born) <= float(q.ttl))
	if queue.is_empty() or t < on_until: return
	var calm := _calm()
	var voice := _voice_busy()
	var best = null
	var boss_bar := _boss_bar()
	for q in queue:
		if not calm and not q.fight_ok: continue
		if str(q.key).begins_with("job_") and preload("res://scripts/level/voice176/voice176.gd").mission_blocked(): continue   # voice176: no mission talk until the fight is over
		if boss_bar and int(q.prio) >= 2: continue
		if preload("res://scripts/level/hints215/hints215.gd").hold(q.fight_ok): continue   # hints215: not while hud93 would hold or stack the card
		if voice and t - float(q.born) < (1.5 if q.talk_ok else (4.0 if q.fight_ok else VOICE_WAIT_MAX)): continue
		var gap := GAP_STORY if int(q.prio) == 0 else GAP
		if q.fight_ok: gap = minf(gap, 2.0)
		if t < on_until + gap: continue
		if best == null or int(q.prio) < int(best.prio) or (int(q.prio) == int(best.prio) and float(q.born) < float(best.born)): best = q
	if best == null: return
	queue.erase(best)
	if best.persist: mark(best.key)
	_in_show = true
	showing_essential = best.fight_ok
	var r = best.fn.call()
	showing_essential = false
	if log_on: _log_poll()
	_in_show = false
	_shown(best.key, r, best, false)

func _shown(key: String, r, opts, direct: bool) -> void:
	var dur := float(r) if (r is float or r is int) and float(r) > 0.0 else float(opts.get("dur", 4.0) if opts is Dictionary else 4.0)
	on_until = maxf(on_until, t + dur)
	shown_log.append([t, key])
	if dump or log_on: print("[teach] %6.1f show %s (%.1f s)%s" % [t, key, dur, " direct" if direct else ""])

## (flow34) a boss bar is up (the Crew Chief, the Crane Bot): their fights teach their own tricks, so the general
## tips (prio 2+: the weapon and dodge cards) hold off until it is down, and expire as usual (they fire again at the
## next chance). The Relay Pylon had four teaching moments in 30 s: the Chief's call, its daze, its panel and a rivet
## glint card. `--no-f34-bosstips` (or `--no-flow34`) turns it off.
var _bosstips := not (_args.has("--no-f34-bosstips") or _args.has("--no-flow34"))
func _boss_bar() -> bool:
	return _bosstips and Game.hud != null and str(Game.hud.get("boss_name")) != ""

## nothing big going on: no cutscene, no input lock, no hard fight beat
func _calm() -> bool:
	if Game.input_locked: return false
	var cs: Node = Game.main.get_node_or_null("Cutscenes") if Game.main else null
	if cs and str(cs.get("playing")) != "": return false
	return not hard_fight()

static func hard_fight() -> bool:
	var st = Game.story
	if st == null or not st.active or st.index < 0 or st.index >= st.zones.size(): return false
	var kind: String = st.zones[st.index].get("kind", "")
	if kind == "boss" or kind == "relay" or kind == "setpiece": return true
	if kind != "": return false
	# a story fight, waves and all (a lull between waves is too short to read a card); a lone straggler
	# with no wave left to come is fine
	var n := 0
	for b in st.alive: if is_instance_valid(b) and not b.dead: n += 1
	return n >= 2 or st.wave < (st.zones[st.index].get("waves", []) as Array).size()

## the cast is talking (crowd walla and the harbour PA don't count: they are background)
const CAST := ["vesk", "dodger", "grudd", "gizmart", "mabbet", "courier", "narrator"]
var _speaker := ""
func _voice_busy() -> bool:
	if not Snd.voice_queue.is_empty(): return true
	if preload("res://scripts/level/l858/l858.gd").citizen_talks(): return true     # l858: nor a citizen near him, after the boss
	return Snd.voice_player != null and Snd.voice_player.playing and _speaker in CAST

static func zone_id() -> String:
	var st = Game.story
	if st and st.has_method("current_id"): return st.current_id()
	return ""

# ---------------------------------------------------------------- --teach-log
var events: Array = []               # { t, kind, text, zone, teach, until }
var _sub_prev := ""
var _ban_prev := ""
var _prompt_prev := ""
var _done := false

## toasts whose title says they teach (the rest are pickups, rewards and counters)
const TEACH_TITLES := ["TRICK:", "DODGER PING", "LOST?", "SLIDE", "WALL KICK", "PERFECT LANDING", "RAIL HOP",
	"RAIL POP", "WRENCH VAULT", "HAZARDS", "GIZMART RESTOCKED", "NEW MOVE"]
const TEACH_VOICE := ["First_", "dodger_job", "vesk_job", "mabbet_cams_1", "courier_hello", "swing_hint"]
var _voiced := {}                    # subtitle text -> true for voiced lines (their subtitle is not logged twice)

func _log_setup() -> void:
	while Game.hud == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var hud = Game.hud
	if "toast_box" in hud: (hud.toast_box as Node).child_entered_tree.connect(_on_toast)
	Snd.line_started.connect(func(id, sp, text): _voiced[str(text)] = true; _ev("voice", "%s: %s" % [sp, text], id))
	Game.objective_set.connect(func(_id, text): _ev("objective", text, ""))
	Game.cutscene_started.connect(func(id): _ev("cutscene", "start " + id, ""))
	Game.cutscene_finished.connect(func(id): _ev("cutscene", "end " + id, ""))
	Game.zone_entered.connect(func(id): _ev("zone", "enter " + id, ""))
	Game.zone_cleared.connect(func(id): _ev("zone", "clear " + id, ""))
	get_tree().node_added.connect(_on_node)

## with --story-auto: the run ends at the boss arena (story-auto stops there); report and quit a bit later
var _auto_seen := false
var _end_t := -1.0
func _log_end(dt: float) -> void:
	var st = Game.story
	if st == null: return
	if st.debug_auto: _auto_seen = true
	elif _auto_seen and _end_t < 0.0: _end_t = 20.0
	if _end_t > 0.0:
		_end_t -= dt
		if _end_t <= 0.0: _report(); get_tree().quit(0)

func _on_toast(card: Node) -> void:
	var d: Dictionary = card.get_meta("d", {})
	_ev("toast", "%s | %s" % [d.get("title", ""), d.get("sub", "")], str(d.get("title", "")))

func _on_node(n: Node) -> void:
	if n is Label3D and (n as Label3D).no_depth_test and (n as Label3D).billboard != 0:
		var s: String = (n as Label3D).text
		if s.length() > 14 and s.contains(" "): _ev("float", s, s)

func _log_poll() -> void:
	var hud = Game.hud
	if hud == null: return
	if hud.sub_text != _sub_prev and hud.sub_t > 0.0:
		_sub_prev = hud.sub_text
		# voiced lines already logged as "voice": only the unvoiced subtitle-only ones here
		if not _voiced.has(str(hud.sub_text)): _ev("sub", "%s: %s" % [hud.sub_who, hud.sub_text], "")
	if hud.sub_t <= 0.0: _sub_prev = ""
	if hud.banner_title != _ban_prev and hud.banner_t > 0.0:
		_ban_prev = hud.banner_title; _ev("banner", "%s | %s" % [hud.banner_title, hud.banner_sub], "")
	if hud.banner_t <= 0.0: _ban_prev = ""
	var pr: String = hud.ext_prompt
	if pr != _prompt_prev:
		_prompt_prev = pr
		if pr != "": _ev("prompt", pr, "")

func _ev(kind: String, text: String, id: String) -> void:
	if not log_on: return
	var teach := false
	var dur := 3.0
	match kind:
		"toast":
			for p in TEACH_TITLES: if id.begins_with(p): teach = true
			dur = 4.0
		"voice":
			for p in TEACH_VOICE: if id.contains(p): teach = true
			if id.begins_with("dodger_pingFirst"): teach = true
			dur = 1.2 + text.length() * 0.06
		"sub":
			dur = 1.2 + text.length() * 0.06
		"float": teach = true; dur = 2.0
		"teach": teach = true; dur = 0.0
	if _in_show: teach = true
	var e := { t = t, kind = kind, text = text, zone = zone_id(), teach = teach, until = t + dur }
	events.append(e)
	print("[teach-log] %7.1f %-9s %-14s %s%s" % [t, kind, e.zone, "* " if teach else "  ", text])

## Prints the timeline summary: teaching moments per minute and the most on screen at once.
func _report() -> void:
	if _done or not log_on: return
	_done = true
	var tm: Array = events.filter(func(e): return e.teach and e.kind != "teach")
	var all: Array = events.filter(func(e): return e.kind in ["toast", "voice", "sub", "float", "banner"])
	var mins := int(ceil(t / 60.0))
	var per := []; per.resize(maxi(1, mins)); per.fill(0)
	var per_all := []; per_all.resize(maxi(1, mins)); per_all.fill(0)
	for e in tm: per[mini(int(e.t / 60.0), per.size() - 1)] += 1
	for e in all: per_all[mini(int(e.t / 60.0), per_all.size() - 1)] += 1
	var max_sim := 0; var max_at := 0.0
	for e in tm:
		var n := 0
		for o in tm: if float(o.t) <= float(e.t) and float(o.until) > float(e.t): n += 1
		if n > max_sim: max_sim = n; max_at = e.t
	var max_all := 0
	for e in all:
		var n := 0
		for o in all: if float(o.t) <= float(e.t) and float(o.until) > float(e.t): n += 1
		max_all = maxi(max_all, n)
	# worst 30 s windows of teaching
	var worst := []
	for e in tm:
		var n := 0
		for o in tm: if float(o.t) >= float(e.t) and float(o.t) < float(e.t) + 30.0: n += 1
		worst.append([n, e.t, e.zone])
	worst.sort_custom(func(a, b): return a[0] > b[0])
	var lines := PackedStringArray()
	lines.append("[teach-log] SUMMARY %s: %.0f s, %d teaching moments, %d messages in all" % ["director OFF" if off else "director on", t, tm.size(), all.size()])
	lines.append("[teach-log] teaching per minute: %s" % str(per))
	lines.append("[teach-log] all messages per minute: %s" % str(per_all))
	lines.append("[teach-log] max teaching on screen at once: %d (at %.1f s), max messages at once: %d" % [max_sim, max_at, max_all])
	var shown := 0
	for w in worst:
		if shown >= 3: break
		lines.append("[teach-log] busiest 30 s: %d teaching moments from %.1f s (%s)" % [w[0], w[1], w[2]])
		shown += 1
	var f := FileAccess.open("user://teach_log_%s.txt" % Game.SAVE_PATH.get_file().get_basename(), FileAccess.WRITE)
	for l in lines: print(l)
	if f:
		for e in events: f.store_line("%7.1f\t%s\t%s\t%s\t%s" % [e.t, e.kind, e.zone, "*" if e.teach else "", e.text])
		for l in lines: f.store_line(l)

# ---------------------------------------------------------------- --teach-pace
## story-auto clears a zone every half second; this holds it back like a first-time player would:
## each wave of a fight stays up a while, switches take a moment, and the trip to the next zone takes as
## long as walking there would. On the way it does what a new player does there: the moves the route
## asks for (their real one-time hints fire) and a Gizmart buy once the shop has opened.
var _pace_zone := -1
var _pace_since := 0.0
var _pace_active := false
var _pace_todo: Array = []           # [game time, Callable]
const WALK := 4.5                    # m/s: a first-timer looks around, misses jumps, goes back
const WAVE_HOLD := 22.0              # seconds each wave stays up
## after clearing <zone>, on the way to the next one: [seconds in, what]
const PACE_ON_WAY := {
	"dodger_launch": [[6.0, "slide"]],
	"plaza": [[8.0, "buy:thump_lobber"], [20.0, "perfect"]],
	"docks": [[5.0, "wall_kick"]],
	"terrace": [[3.0, "double_jump"], [14.0, "glide"]],
	"gardens": [[6.0, "rail_switch"]],
	"mast": [[10.0, "rail_pop"], [16.0, "buy:scatter_bloom"]],
}
func _pace() -> void:
	var st = Game.story
	if st == null or not st.debug_auto or st.index < 0 or st.index >= st.zones.size(): return
	if Game.combat: Game.combat.invuln = 999.0
	if st.index != _pace_zone or st.active != _pace_active:
		if not st.active and st.index > 0:
			for w in PACE_ON_WAY.get(st.zones[st.index - 1].id, []): _pace_todo.append([t + float(w[0]), w[1]])
		_pace_zone = st.index; _pace_active = st.active; _pace_since = t
	for w in _pace_todo.duplicate():
		if t >= float(w[0]): _pace_todo.erase(w); _pace_do(str(w[1]))
	var z: Dictionary = st.zones[st.index]
	var kind: String = z.get("kind", "")
	var hold := 0.0
	if not st.active:
		var prev: Vector3 = Game.player.global_position if Game.player else Vector3.ZERO
		var c: Vector2 = z.rect.get_center()
		hold = clampf(Vector2(prev.x - c.x, prev.z - c.y).length() / WALK, 8.0, 60.0)
	else:
		match kind:
			"activate": hold = 20.0
			"setpiece": hold = 25.0
	if kind == "" and st.active:
		if st.wave_age < WAVE_HOLD: st.debug_t = maxf(st.debug_t, 0.6)
	elif t - _pace_since < hold:
		st.debug_t = maxf(st.debug_t, 0.6)

var _pace_tries := {}
func _pace_do(what: String) -> void:
	var pl = Game.player
	if what.begins_with("again:"):
		what = what.substr(6)
		if seen(what): return
	if what.begins_with("buy:"):
		print("[teach-pace] buys " + what.substr(4)); Game.unlock(what.substr(4)); return
	if pl == null or not pl.has_method("_hint") or not pl.has_method("_btn"): return
	print("[teach-pace] does " + what)
	# a player keeps doing a move: try again in a while if its hint has not made it on screen yet
	if _pace_tries.get(what, 0) < 6:
		_pace_tries[what] = _pace_tries.get(what, 0) + 1
		_pace_todo.append([t + 15.0, "again:" + what])
	match what:
		"slide": pl._hint("slide", "SLIDE", "Keep holding %s at the end of a dash to slide under gaps." % pl._btn("dash"))
		"double_jump": pl._hint("double_jump", "DOUBLE JUMP", "Press %s again in the air for a jetpack boost up to high ledges." % pl._btn("jump"))
		"glide": pl._hint("glide", "GLIDE", preload("res://scripts/level/a11y495/a11y495_hold.gd").glide_words(pl._btn("jump")))   # a11y495: JUMP on TOGGLE glides by itself
		"wall_kick": pl._hint("wall_kick", "WALL KICK", "Out of jumps against a wall? Press %s again to kick off it." % pl._btn("jump"))
		"perfect": pl._hint("perfect", "PERFECT LANDING", "Press %s right as you land to keep your speed." % pl._btn("jump"))
		"rail_switch": pl._hint("rail_switch", "RAIL HOP", preload("res://scripts/level/hints215/hints215.gd").rail_hop(pl, "%s sideways and press %s on a rail to hop onto the next one." % [pl._btn("stick"), pl._btn("jump")]))
		"rail_pop": pl._hint("rail_pop", "RAIL POP", "Press %s right at the end of a rail for a burst of speed." % pl._btn("jump"))
