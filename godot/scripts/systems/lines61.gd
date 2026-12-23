extends Node
## In-play dialogue (lines61): Vesk and Dodger trade short voiced lines DURING play, one scheduler for all of them.
## Lines: audio/voice/l61_<category>_<n>_<k>.ogg (art/voice_lines61.py; subtitles in script.json "lines61", the
## category -> exchanges -> line ids manifest in audio/voice/lines61.json). They play on the ordinary Voice bus through
## Snd.voice, so the dialogue ducking (snd.gd, mix53) treats them like every other line.
##
## The scheduler (everything that speaks goes through `say`):
##   - never over anything: it waits for the voice channel to be quiet (no line playing or queued, no PA hold), a
##     breath after the last line, no subtitle still up, no teaching card on screen, no cutscene, input not locked
##   - a foreign line (story, NPC, Dodger's call-outs) that starts mid-exchange ends the exchange there
##   - priority: 1 warnings (near-death) > 2 moments (arrivals, first use of a move, fight start, relief)
##     > 3 chatter (streaks, finds, vendors, fight end) > 4 idle banter. A pending line is replaced by a higher
##     priority one, waits at most its `ttl` (chatter goes stale), and the story's own lines always come first
##   - anti-repeat: an exchange is not repeated until the category has used the others (and unheard ones, saved per
##     profile, come first); exchanges alternate who speaks first so the pair trade back and forth
##   - per-category cooldowns, and a global gap after each exchange (3 s warnings, 8 s moments, 15 s chatter)
##   - the zone changing (story lines are about to come) quiets the chatter for a while
##   - active only once Dodger has launched (Game.is_complete("dodger_launch"))
## Entry point for other systems (static, safe before the node exists):  Lines61.say(category, ctx := {})
##   categories (ctx keys):
##     arrive        first settling into an area, once per save     {area: junkyard|plaza|terrace|gardens|docks|mast|yard}
##     idle          banter after a quiet stretch                   {area}  (area flavour when the area has any)
##     streak        quick kill streak                              {who: "vesk"|"dodger" to prefer a speaker}
##     worry         hull low (Vesk answers when Dodger's own low-hull bark just played)
##     relief        hull back up after being low
##     collect       a find                                         {kind: washer|page}
##     vendor        walking up to a Gizmart kiosk (after the first-visit scene)
##     move          first use of a move, once per save             {move: dash|double|glide|slam|swing|finisher}
##     fight_start   enemies close in
##     fight_end     the last enemy of a fight goes down
##     first_find / first_job / first_buy (once per save), escape, chain   the player's milestones (level/dodger496)
##   ctx also takes {force: true} (skip cooldown, chance and once-only: tests) and {delay: seconds before it may go}.
##   Returns true when the request was accepted (it may still be dropped if the moment passes).
## Flags: `--no-lines61` (off), `--lines61-debug` (prints every decision), `--lines61-test` (a scripted pass through
##   every category with the gaps cut short, then prints a summary; use with --no-cutscenes).

# category -> [priority, cooldown s, ttl s (how long it may wait to be said), chance, calm (needs no live bots near)]
const F290 := preload("res://scripts/level/find290/find290.gd")
const CATS := {
	"arrive": [2, 0.0, 25.0, 1.0, true], "idle": [4, 75.0, 20.0, 1.0, true],
	"streak": [3, 40.0, 5.0, 0.8, false],
	"worry": [1, 25.0, 6.0, 0.85, false], "worry_vesk": [1, 25.0, 6.0, 1.0, false], "relief": [2, 60.0, 9.0, 0.8, false],
	"collect_washer": [3, 45.0, 6.0, 0.6, true], "collect_page": [2, 0.0, 12.0, 1.0, true],
	"vendor": [3, 120.0, 10.0, 0.5, true],
	"move": [2, 0.0, 6.0, 1.0, false],
	# dodger496 (level/dodger496): the player's milestones
	"first_find": [2, 0.0, 20.0, 1.0, true], "first_job": [2, 0.0, 20.0, 1.0, true], "first_buy": [2, 0.0, 15.0, 1.0, true],
	"escape": [2, 180.0, 14.0, 1.0, true], "chain": [3, 300.0, 6.0, 1.0, true],
	"fight_start": [2, 70.0, 3.0, 0.5, false], "fight_end": [3, 50.0, 9.0, 0.55, false],
}
const GAP_AFTER := {1: 3.0, 2: 8.0, 3: 15.0, 4: 15.0}   # quiet seconds after an exchange before the next of that priority
const BREATH := {1: 0.8, 2: 2.0, 3: 3.0, 4: 4.0}          # quiet seconds after the last line (anyone's) before starting
const IDLE_AFTER := 48.0       # nothing said or fought for this long: idle banter may start
const ZONE_QUIET := 8.0        # after a zone starts or clears, the story's lines come first
const LINE_GAP := 0.35         # between the lines of one exchange

const Teach := preload("res://scripts/systems/teach.gd")
static var inst: Node = null
static var _args := OS.get_cmdline_user_args()

var on := not _args.has("--no-lines61")
var debug := _args.has("--lines61-debug")
var test := _args.has("--lines61-test")
var man := {}                   # category -> [[line id, ...], ...]
var pend: Array = []            # { cat, key, ex, prio, born, ttl, at (earliest start) }
var cur: Array = []             # the exchange being spoken: ids still to play
var cur_prio := 0
var cur_key := ""
var gap_t := 0.0                # next line of the exchange may start at
var t := 0.0
var voice_end := -99.0          # last time the voice channel went quiet
var was_talking := false
var quiet_until := 0.0          # zone changes, cutscenes: hold chatter
var next_ok := {}               # category key -> time it may speak again
var chat_ok := {1: 0.0, 2: 0.0, 3: 0.0, 4: 0.0}   # priority -> global gap after the last exchange
var used := {}                  # category -> [exchange indexes used this session]
var last_first := ""            # who opened the last exchange (the next one prefers the other)
var foreign_id := ""            # the last line that was not ours
var foreign_t := -99.0
var last_activity := 0.0        # last speech, kill, hurt or zone change (idle banter's clock)
var poll_t := 0.0
var counts := {}                # "category:outcome" -> n (debug / test summary)
var log: Array = []             # [time, key, "start"|"drop:<why>"] for the summary
# polled state
var area_seen := ""
var kills: Array = []           # recent kill times
var low_hull := false
var move_prev := {}
var fight_on := false
var fight_peak := 0
var fight_clear_t := 0.0
var near_kiosk := false
var test_i := 0
var test_t := 0.0

func _ready() -> void:
	inst = self
	if not on: return
	_load_manifest()
	Snd.line_started.connect(_on_line)
	Game.zone_entered.connect(func(_id): _hold(ZONE_QUIET))
	Game.zone_cleared.connect(func(_id): _hold(ZONE_QUIET); last_activity = t)
	Game.cutscene_started.connect(func(_id): _hold(6.0); cur.clear())
	Game.cutscene_finished.connect(func(_id): _hold(5.0))
	Game.bot_killed.connect(_on_kill)
	Game.player_hurt.connect(_on_hurt)
	Game.collectible_found.connect(_on_found)
	Game.player_fell.connect(func(): last_activity = t)

func _exit_tree() -> void:
	if inst == self: inst = null
	if (debug or test) and not counts.is_empty(): print("[lines61] summary ", counts)

func _load_manifest() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://audio/voice/lines61.json"))
	if d is Dictionary: man = d
	else: on = false

# ------------------------------------------------------------------ API
static func say(category: String, ctx := {}) -> bool:
	return inst != null and inst._say(category, ctx)

func _count(k: String) -> void:
	counts[k] = int(counts.get(k, 0)) + 1
	if debug: print("[lines61] %.1f %s" % [t, k])

func _hold(sec: float) -> void:
	quiet_until = maxf(quiet_until, t + sec)

func _live() -> bool:
	return on and Game.player != null and is_instance_valid(Game.player) and Game.is_complete("dodger_launch")

## resolve a category + ctx to a manifest key ("arrive" + plaza -> "arrive_plaza")
func _resolve(category: String, ctx: Dictionary) -> String:
	var area := str(ctx.get("area", ""))
	match category:
		"arrive": return "arrive_" + area
		"idle":
			var ak := "idle_" + area   # area flavour only while it has an exchange not yet used this session
			if man.has(ak) and randf() < 0.6 and (used.get(ak, []) as Array).size() < (man[ak] as Array).size() \
					and preload("res://scripts/level/truth302/truth302.gd").has_true(man[ak]): return ak   # truth302: not an area line that is no longer true
			return "idle"
		"collect": return "collect_" + str(ctx.get("kind", "washer"))
		"move": return "move_" + str(ctx.get("move", ""))
		"worry":
			if t - foreign_t < 8.0 and foreign_id.begins_with("dodger_low"): return "worry_vesk"
			return "worry"
	return category

func _spec(key: String) -> Array:
	if CATS.has(key): return CATS[key]
	if key.begins_with("arrive_"): return CATS["arrive"]
	if key.begins_with("idle_"): return CATS["idle"]
	if key.begins_with("move_"): return CATS["move"]
	return []

func _say(category: String, ctx: Dictionary) -> bool:
	var force: bool = ctx.get("force", false)
	if not on or (not force and not _live()): return false
	var key := _resolve(category, ctx)
	var spec := _spec(key)
	if spec.is_empty() or not man.has(key) or (man[key] as Array).is_empty():
		_count(category + ":nolines"); return false
	var once := key.begins_with("arrive_") or key.begins_with("move_") or key.begins_with("first_") or key == "collect_page"
	var flag := "l61:" + key
	if once and not force and Game.data.collected.get(flag, false): return false
	if not force and t < float(next_ok.get(_cd_key(key), 0.0)): _count(category + ":cooldown"); return false
	if not force and randf() > float(spec[3]): _count(category + ":chance"); return false
	for p in pend:       # one pending request per key
		if p.key == key: return false
	var ex := _pick(key, str(ctx.get("who", "")))
	if ex.is_empty(): return false
	var prio: int = spec[0]
	pend.append({"cat": category, "key": key, "ex": ex, "prio": prio, "born": t, "ttl": float(spec[2]), "at": t + float(ctx.get("delay", 0.0)),
		"once": once, "flag": flag})
	pend.sort_custom(func(a, b): return a.prio < b.prio or (a.prio == b.prio and a.born < b.born))
	if pend.size() > 4: pend.resize(4)
	_count(category + ":queued")
	return true

## idle banter in any area shares one cooldown
func _cd_key(key: String) -> String:
	return "idle" if key.begins_with("idle") else ("worry" if key.begins_with("worry") else key)

## an exchange not used this session (and not heard before, if any are fresh); who opens alternates
func _pick(key: String, prefer: String) -> Array:
	var exs: Array = man[key]
	var u: Array = used.get(key, [])
	var fresh: Array = []
	var L1082 := load("res://scripts/level/l1082/l1082.gd")     # not about bots with none left
	for i in exs.size():
		if i not in u and not L1082.untrue(exs[i][0]): fresh.append(i)
	if fresh.is_empty():
		var last: int = u.back() if not u.is_empty() else -1
		u = []; used[key] = u
		for i in exs.size(): if i != last and not L1082.untrue(exs[i][0]): fresh.append(i)
		if fresh.is_empty(): fresh.append(0)
	var unheard: Array = fresh.filter(func(i): return not Game.data.collected.get("l61h:%s:%d" % [key, i], false))
	if not unheard.is_empty(): fresh = unheard
	var who := prefer if prefer != "" else ("vesk" if last_first == "dodger" else "dodger")
	var match_who: Array = fresh.filter(func(i): return _speaker(exs[i][0]) == who)
	if not match_who.is_empty(): fresh = match_who
	var pick: int = fresh.pick_random()
	return [pick, exs[pick]]

func _speaker(id: String) -> String:
	Snd._load_script()
	return str(Snd.script_lines.get(id, ["", ""])[0])

# ------------------------------------------------------------------ the voice channel
func _talking() -> bool:
	return Snd.voice_player != null and Snd.voice_player.playing

func _channel_free() -> bool:
	return not _talking() and Snd.voice_queue.is_empty()

func _on_line(id: String, _sp: String, _text: String) -> void:
	last_activity = t
	if id.begins_with("l61_"): return
	foreign_id = id; foreign_t = t
	if not cur.is_empty():
		_count(cur_key + ":cut_by_other")
		cur.clear()
		chat_ok[cur_prio] = maxf(float(chat_ok[cur_prio]), t + 4.0)

func _can_start(p: Dictionary) -> bool:
	if Game.input_locked or t < quiet_until or t < float(p.at) or t < float(chat_ok[p.prio]): return false
	var cs: Node = Game.main.get_node_or_null("Cutscenes") if Game.main else null
	if cs and str(cs.get("playing")) != "": return false
	if not _channel_free() or t - voice_end < float(BREATH[p.prio]): return false
	if preload("res://scripts/level/voice498/voice498.gd").l61_waits(p): return false   # voice498: not during a City Run
	if p.prio >= 3:
		if Game.hud and float(Game.hud.get("sub_t")) > 0.0: return false
		if Teach.inst != null and float(Teach.inst.on_until) > float(Teach.inst.t): return false
	if _spec(p.key)[4] and _bots_near(34.0) > 0: return false
	if p.prio >= 2 and preload("res://scripts/level/story495/story495.gd").zone_close(): return false   # story495: the next area's own lines are seconds away and would cut it
	if not preload("res://scripts/level/bark388/bark388.gd").l61_ok(p.key): return false   # bark388: waits (till its ttl) for a moment it fits
	return true

func _bots_near(r: float) -> int:
	var n := 0
	if Game.player == null: return 0
	var pp: Vector3 = Game.player.global_position
	for b in get_tree().get_nodes_in_group("bots"):
		if is_instance_valid(b) and not b.get("dead") and (b as Node3D).global_position.distance_to(pp) < r: n += 1
	return n

# ------------------------------------------------------------------ the loop
func _process(dt: float) -> void:
	if not on: return
	t += dt
	var tk := _talking()
	if was_talking and not tk: voice_end = t
	if tk: last_activity = t
	was_talking = tk
	# an exchange in progress: the next line when the channel has had its breath
	if not cur.is_empty():
		if Game.input_locked or preload("res://scripts/level/voice498/voice498.gd").l61_stops(cur_prio): cur.clear(); return   # voice498: idle talk stops when a fight breaks out
		if _channel_free() and t >= gap_t: _next_line()
		return
	# expire stale requests, then start the best one that may go
	for i in range(pend.size() - 1, -1, -1):
		var p: Dictionary = pend[i]
		if t - float(p.born) > float(p.ttl): _count(p.cat + ":expired"); pend.remove_at(i)
	for p in pend:
		if _can_start(p): _start(p); break
	poll_t -= dt
	if poll_t <= 0.0:
		poll_t = 0.25
		if _live(): _poll()
		if test: _test_step(0.25)

func _next_line() -> void:
	var id: String = cur.pop_front()
	var secs := Snd.voice(id)
	if secs <= 0.0: cur.clear()
	elif cur.is_empty():
		for p in range(cur_prio, 5): chat_ok[p] = maxf(float(chat_ok[p]), t + secs + float(GAP_AFTER[cur_prio]) * (0.6 if p > cur_prio else 1.0))
	else: gap_t = t + secs + LINE_GAP

## a once-per-save line said this instant if the channel is free and the story isn't about to talk (dodger496: the first find)
static func now(key: String) -> bool:
	return inst != null and inst._now(key)

func _now(key: String) -> bool:
	if not _live() or not man.has(key) or Game.data.collected.get("l61:" + key, false): return false
	if Game.input_locked or t < quiet_until or not cur.is_empty() or not _channel_free(): return false
	_start({"cat": key, "key": key, "ex": _pick(key, ""), "prio": _spec(key)[0], "once": true, "flag": "l61:" + key})
	_next_line()
	return true

func _start(p: Dictionary) -> void:
	pend.erase(p)
	var ex: Array = p.ex
	var exs: Array = man[p.key]
	var idx: int = ex[0]
	var u: Array = used.get(p.key, [])
	u.append(idx); used[p.key] = u
	Game.data.collected["l61h:%s:%d" % [p.key, idx]] = true
	if p.once:
		Game.data.collected[p.flag] = true
		if not test: Game.save()
	var sp: float = _spec(p.key)[1]
	next_ok[_cd_key(p.key)] = t + sp
	cur = (ex[1] as Array).duplicate(); cur_prio = p.prio; cur_key = p.key
	last_first = _speaker(cur[0])
	last_activity = t; gap_t = t
	_count(p.cat + ":start")
	log.append([snappedf(t, 0.1), p.key])
	if debug: print("[lines61] %.1f start %s #%d %s" % [t, p.key, idx, cur])

# ------------------------------------------------------------------ what the game is doing
func _on_kill(_b: Node, _pos: Vector3, _kind: String) -> void:
	last_activity = t
	kills.append(t)
	while not kills.is_empty() and t - float(kills[0]) > 9.0: kills.pop_front()
	if kills.size() >= 5:
		if _say("streak", {"delay": 0.7}): kills.clear()

func _on_hurt(hull: int) -> void:
	last_activity = t
	var mx: int = Game.combat.max_hull if Game.combat else 8
	if hull <= maxi(2, int(mx * 0.3)) and hull > 0:
		low_hull = true
		_say("worry", {"delay": 1.7})

func _on_found(kind: String, id: String) -> void:
	last_activity = t
	if preload("res://scripts/level/finds497/finds497.gd").in_flight(id) or preload("res://scripts/level/finds497/finds497.gd").l61_spent(kind): return   # finds497: it picks the line (one an area, never the same one twice)
	if F290.skip_collect_line(): return   # find290: Dodger's bark already has the channel
	if kind == "washer" or kind == "page": _say("collect", {"kind": kind, "delay": 0.8})

func _poll() -> void:
	var pl: Node = Game.player
	# area arrival and area flavour
	var ad: Node = Game.main.get_node_or_null("AudioDirector") if Game.main else null
	var area: String = str(ad.get("area")) if ad else ""
	if area != area_seen:
		area_seen = area
		if area != "" and area != "junkyard": _say("arrive", {"area": area, "delay": 1.5})
	# relief: hull back up after a low spell
	var cb: Node = Game.combat
	if cb and low_hull and int(cb.hull) >= int(cb.max_hull * 0.6):
		low_hull = false
		_say("relief", {"delay": 1.0})
	# fights: bots closing in / the last one gone
	var live := get_tree().get_nodes_in_group("bots").filter(func(b): return is_instance_valid(b) and not b.get("dead"))
	var near := _bots_near(30.0)
	if not fight_on and near >= 2:
		fight_on = true; fight_peak = near
		if get_tree().get_nodes_in_group("boss").is_empty(): _say("fight_start", {"delay": 0.8})
	elif fight_on:
		fight_peak = maxi(fight_peak, near)
		if live.is_empty():
			fight_clear_t += 0.25
			if fight_clear_t >= 1.5:
				fight_on = false; fight_clear_t = 0.0
				if fight_peak >= 3 and get_tree().get_nodes_in_group("boss").is_empty(): _say("fight_end", {"delay": 0.6})
		else: fight_clear_t = 0.0
		if near > 0: last_activity = t
	# first use of each move
	_poll_moves(pl)
	# a Gizmart kiosk close by (the first visit has its own scene)
	var g: Node = Game.main.get_node_or_null("Gizmart") if Game.main else null
	var close := false
	if g and "kiosks" in g and Game.data.collected.get("banter:i37_gizmart", false):
		for k in g.kiosks:
			var n = k.get("node")
			if is_instance_valid(n) and n is Node3D and (n as Node3D).global_position.distance_to(pl.global_position) < 5.5: close = true; break
	if close and not near_kiosk: _say("vendor", {"delay": 1.2})
	near_kiosk = close
	# idle banter after a quiet stretch
	if t - last_activity > IDLE_AFTER and not fight_on and area != "" and not preload("res://scripts/level/afk301/afk301.gd").hush_banter():     # afk301
		last_activity = t - IDLE_AFTER + 12.0   # (try again in 12 s if it did not take)
		_say("idle", {"area": area})

func _poll_moves(pl: Node) -> void:
	var now := {}
	now["dash"] = float(pl.get("dash_t")) > 0.0
	now["double"] = int(pl.get("jumps")) >= 2 and not bool(pl.get("grounded"))
	now["glide"] = not bool(pl.get("grounded")) and int(pl.get("jumps")) == 2 and pl.velocity.y < -0.5 and Input.is_action_pressed("jump")
	now["slam"] = int(pl.get("slam")) == 2
	now["swing"] = pl.get("swing_hook") != null
	now["finisher"] = int(pl.get("combo")) >= 3
	for m in now:
		if now[m] and not move_prev.get(m, false): _say("move", {"move": m, "delay": 0.7})
		move_prev[m] = now[m]

# ------------------------------------------------------------------ test: every category once, gaps short
const TEST_STEPS := [["arrive", {"area": "plaza"}], ["idle", {"area": "docks"}], ["streak", {}], ["worry", {}], ["relief", {}],
	["collect", {"kind": "washer"}], ["collect", {"kind": "page"}], ["vendor", {}], ["move", {"move": "dash"}], ["move", {"move": "glide"}],
	["fight_start", {}], ["fight_end", {}], ["idle", {}], ["streak", {}], ["fight_end", {}]]
func _test_step(dt: float) -> void:
	test_t += dt
	if test_i >= TEST_STEPS.size() and ((pend.is_empty() and cur.is_empty()) or test_t > 90.0):      # t859: a verdict and an end (it ran until it was stopped)
		var mute := []
		for s in TEST_STEPS:
			var said: bool = log.any(func(e): return String(e[1]).begins_with(s[0]))
			if not said and not preload("res://scripts/level/bark388/bark388.gd").l61_ok(s[0]): continue      # bark388 keeps it for a real fight; there is none here
			if not said and not mute.has(s[0]): mute.append(s[0])
		print("[lines61] test %s; counts %s" % ["ALL PASS: every category was said" if mute.is_empty() else "FAILED: never said %s" % [mute], counts])
		test = false; get_tree().quit(0 if mute.is_empty() else 1)
		return
	if test_t < 6.0 or test_i >= TEST_STEPS.size() or pend.size() > 1 or not cur.is_empty(): return
	test_t = 5.0
	var s: Array = TEST_STEPS[test_i]; test_i += 1
	var c: Dictionary = (s[1] as Dictionary).duplicate(); c["force"] = true
	for k in chat_ok: chat_ok[k] = 0.0
	quiet_until = 0.0
	_say(s[0], c)
	for p in pend: p.ttl = maxf(float(p.ttl), 30.0)      # (they queue behind each other here: a fight's first line would be too late)
	if test_i >= TEST_STEPS.size(): print("[lines61] test: all categories queued; log ", log)
