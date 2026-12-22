extends Node
## flow34: level pacing tools (2026-12-05). Two debug flags, nothing in normal play:
##   `--flow-log`   per story zone, how the time is spent: travel (heading there), the zone itself, and inside those
##                  fighting (bots up / boss / set piece), cutscenes, story beats, cast talk, locked input, and "quiet
##                  travel" (walking more than QUIET s with no line, beat, card or fight). Also every voice line that
##                  started more than LAG s after it was queued (stacked talk) and the deepest the voice queue got.
##                  Prints a table when story-auto reaches the boss (or at exit) and writes user://flow_<save>.txt.
##   `--flow-pace`  with --story-auto: a first-playthrough clock instead of the half-second teleports. Each trip to
##                  the next goal takes the time the route would take a first-timer (the wayfinding route: from the
##                  last goal through the way-in points, at WALK m/s, plus climb and a try or two at each gappy leg,
##                  plus the rides in RIDE), each fight wave stays up for that zone's measured time per wave (FIGHT,
##                  from `--enemy-test=zone --et-bot --et-weak`), switches and set pieces take a while. Vesk is
##                  invulnerable meanwhile, and carried along the route as the clock runs (a ghost walk), so story
##                  beats (with their real quiet/range rules), route skirmishes and finds trigger where they would.
##                  `--flow-rush`: the same at full run speed, for a player who heads straight on (stale beats etc.).
##                  Level data (Game.level metas flow_fight / flow_ride / flow_piece, per zone id).
## The pacing fixes themselves live in scripts/level/areas/z_flow34.gd (`--no-flow34` turns them all off).

static var _args := OS.get_cmdline_user_args()
var log_on := _args.has("--flow-log")
var pace := _args.has("--flow-pace")

const QUIET := 15.0       # s of nothing happening on a trip before it counts as dead time
const LAG := 8.0          # s a voice line may wait in the queue before it counts as stacked
const WALK := 5.0         # m/s: a first-timer runs (8.4 m/s) but stops to look round, turns, misses a jump
const CLIMB := 0.5        # s per metre climbed or dropped (ledges, ladders, glides)
const GAPPY := 4.0        # s extra for a leg with a gap in it (a jump, a hook, a rail to find)
const SWITCH := 4.0       # s at a switch (walk up, whack, watch)
## seconds per fight wave for an average player (Skyharbor: `--et-weak` autoplayer fight_t / waves, flow34 baseline)
var FIGHT := {}
## extra seconds on the trip to a zone for rides and waits the straight-line route does not see
var RIDE := {}
## seconds a zone of kind "setpiece" takes (its own piece) and per-switch extra for activate zones
var PIECE := {}

var t := 0.0
var rows := {}            # zone index -> { id, kind, travel, zone, fight, cut, beat, talk, lock, quiet, lines, lag }
var _quiet_run := 0.0
var _q_seen := {}         # voice id -> time it was first seen in the queue
var max_queue := 0
var lags: Array = []      # [t, zone, id, lag]
var _done := false
var _auto_seen := false
const BREATHER := 20.0    # s without a fight that count as a breather between two fights
var chains: Array = []    # [start t, fighting s, end t, zones] runs of fights with no breather between
var _chain: Array = []
var _calm := 0.0

func _ready() -> void:
	if not (log_on or pace): set_process(false); return
	process_mode = Node.PROCESS_MODE_ALWAYS
	var L = Game.level
	if L and L.has_meta("flow_fight"): FIGHT = L.get_meta("flow_fight")
	if L and L.has_meta("flow_ride"): RIDE = L.get_meta("flow_ride")
	if L and L.has_meta("flow_piece"): PIECE = L.get_meta("flow_piece")
	Snd.line_started.connect(_on_line)
	Game.cutscene_started.connect(func(id): _mark("cut " + id))
	Game.zone_entered.connect(func(id): _mark("enter " + id))
	Game.zone_cleared.connect(func(id): _mark("clear " + id))

func _exit_tree() -> void:
	if log_on: _report()

func _row(i: int) -> Dictionary:
	if not rows.has(i):
		var st = Game.story
		var z: Dictionary = st.zones[i] if st and i >= 0 and i < st.zones.size() else {}
		rows[i] = { id = z.get("id", "?"), kind = z.get("kind", "fight") if z.get("kind", "") != "" else "fight", travel = 0.0,
			zone = 0.0, fight = 0.0, cut = 0.0, beat = 0.0, talk = 0.0, lock = 0.0, quiet = 0.0, lines = 0, lag = 0, est = 0.0 }
	return rows[i]

func _mark(what: String) -> void:
	if log_on and _args.has("--flow-verbose"): print("[flow] %7.1f %s" % [t, what])

func _on_line(id: String, _sp: String, _txt: String) -> void:
	var st = Game.story
	if st == null or st.index < 0: return
	var r := _row(st.index)
	r.lines += 1
	var q0: float = _q_seen.get(id, t)
	_q_seen.erase(id)
	if t - q0 > LAG:
		r.lag += 1; lags.append([t, r.id, id, t - q0])

func _process(dt: float) -> void:
	var st = Game.story
	if st == null or Game.player == null or st.index < 0 or st.index >= st.zones.size(): return
	if get_tree().paused: return
	t += dt
	if pace: _pace(st)
	if not log_on: return
	var at_boss: bool = st.active and st.zones[st.index].get("kind", "") == "boss"
	if st.debug_auto and not at_boss: _auto_seen = true
	elif _auto_seen and not _done:
		# story-auto stops at the boss arena (or the walk got there first): the run is measured (the boss fight itself
		# is not simulated)
		_report()
		if pace: get_tree().create_timer(1.0, true, false, true).timeout.connect(func(): get_tree().quit(0))
	for id in Snd.voice_queue: if not _q_seen.has(id): _q_seen[id] = t
	max_queue = maxi(max_queue, Snd.voice_queue.size())
	var r := _row(st.index)
	var cs: Node = Game.main.get_node_or_null("Cutscenes")
	var cut: bool = cs != null and str(cs.get("playing")) != ""
	var sb: Node = Game.main.get_node_or_null("StoryBeats")
	var beat: bool = sb != null and bool(sb.get("busy"))
	var talk: bool = Snd.talking() and not cut
	var fight := false
	if st.active:
		var kind: String = st.zones[st.index].get("kind", "")
		fight = kind in ["boss", "setpiece", "relay"]
		r.zone += dt
	if not fight:
		var pp: Vector3 = Game.player.global_position
		for b in get_tree().get_nodes_in_group("bots"):
			if is_instance_valid(b) and not b.get("dead") and (b as Node3D).global_position.distance_to(pp) < 30.0: fight = true; break
	if not st.active: r.travel += dt
	if fight: r.fight += dt
	# fight chains: fighting with less than BREATHER s of calm between
	if fight:
		if _chain.is_empty(): _chain = [t, 0.0, t, [r.id]]
		_chain[1] += dt; _chain[2] = t; _calm = 0.0
		if not (_chain[3] as Array).has(r.id): (_chain[3] as Array).append(r.id)
	elif not _chain.is_empty():
		_calm += dt
		if _calm > BREATHER: chains.append(_chain); _chain = []
	if cut: r.cut += dt
	elif Game.input_locked: r.lock += dt
	if beat: r.beat += dt
	if talk: r.talk += dt
	# dead time: a trip with nothing going on (no line, beat, cutscene, fight, card)
	var busy: bool = cut or beat or talk or fight or st.active or (Game.hud and float(Game.hud.get("banner_t")) > 0.0)
	if busy:
		if _quiet_run > QUIET: r.quiet += _quiet_run - QUIET
		_quiet_run = 0.0
	else: _quiet_run += dt

# ---------------------------------------------------------------- --flow-pace
var _p_index := -1
var _p_active := false
var _p_since := 0.0
var _p_hold := 0.0
var _p_from := Vector3.ZERO
var _p_path: Array = []       # the trip being walked: points from where the last goal ended to this one
var _p_len := 0.0

func _pace(st) -> void:
	if not st.debug_auto: return
	if Game.combat: Game.combat.invuln = 999.0
	var z: Dictionary = st.zones[st.index]
	var kind: String = z.get("kind", "")
	if st.index != _p_index or st.active != _p_active:
		if _p_index < 0: _p_from = Game.level.start_pos
		_p_index = st.index; _p_active = st.active; _p_since = t
		if not st.active:
			_p_path = route(z, _p_from)
			_p_hold = trip_time(_p_path) + float(RIDE.get(z.id, 0.0))
			_p_len = 0.0
			for k in range(1, _p_path.size()): _p_len += (_p_path[k] as Vector3).distance_to(_p_path[k - 1])
			_row(st.index).est = _p_hold
			_p_from = goal(z)
		else:
			_p_path = []
			_p_hold = float(PIECE.get(z.id, 25.0)) if kind == "setpiece" else 0.0
		if kind == "activate" and not z.get("switches", []).is_empty(): _p_from = (z.switches[-1] as Dictionary).pos
	preload("res://scripts/level/misc493/park493.gd").step(st, z, goal(z), t)   # park493: the bot doesn't stand in one spot all zone
	if st.active and kind == "":
		var w: int = maxi(1, (z.get("waves", []) as Array).size())
		if st.wave_age < float(FIGHT.get(z.id, 20.0 * w)) / w: st.debug_t = maxf(st.debug_t, 0.6)
	elif st.active and kind == "activate":
		# the zone's measured time, spread over its switches (the walks between them and the squads they draw)
		var n: int = maxi(1, (z.get("switches", []) as Array).size())
		var total: float = float(FIGHT.get(z.id, n * (SWITCH + 10.0)))
		if t - _p_since < total * float(st.switched + 1) / n: st.debug_t = maxf(st.debug_t, 0.6)
	elif t - _p_since < _p_hold:
		st.debug_t = maxf(st.debug_t, 0.6)
		if not st.active and _p_path.size() > 1: _walk(clampf((t - _p_since) / maxf(_p_hold, 0.1), 0.0, 1.0))

## the ghost walk: Vesk is carried along the trip's route as the clock runs, so what the route triggers (story beats,
## route skirmishes, finds' talk) happens where and when it would (he floats, no physics; story-auto puts him down)
func _walk(u: float) -> void:
	var want := u * _p_len
	var a: Vector3 = _p_path[0]
	for k in range(1, _p_path.size()):
		var b: Vector3 = _p_path[k]
		var d := a.distance_to(b)
		if want <= d or k == _p_path.size() - 1:
			var p := a.lerp(b, clampf(want / maxf(d, 0.01), 0.0, 1.0))
			Game.player.global_position = p + Vector3(0, 0.3, 0); Game.player.velocity = Vector3.ZERO
			if _args.has("--flow-verbose") and int(t * 2.0) % 6 == 0 and int((t - get_process_delta_time()) * 2.0) % 6 != 0:
				print("[flow] %7.1f walk %.2f at %s" % [t, u, p.snapped(Vector3(0.1, 0.1, 0.1))])
			return
		want -= d; a = b

## the trip to zone z from `from`: through the wayfinding way-in points to the goal (its first switch)
func route(z: Dictionary, from: Vector3) -> Array:
	var L = Game.level
	var pts: Array = [(L.get_meta("flow_from", {}) as Dictionary).get(z.id, from)]
	var wf: Node = Game.main.get_node_or_null("Wayfinding")
	if wf and wf.get_script():
		var via: Array = (wf.get_script().get_script_constant_map().get("VIA", {}) as Dictionary).get(z.id, [])
		pts.append_array(via.slice(int((L.get_meta("flow_skip_via", {}) as Dictionary).get(z.id, 0))))
	if z.get("kind", "") == "activate" and not z.get("switches", []).is_empty(): pts.append((z.switches[0] as Dictionary).pos)
	else: pts.append(goal(z))
	return pts

## seconds to walk a route: run speed with the first-timer's stops, climbs, and a try or two at each gap
func trip_time(pts: Array) -> float:
	var s := 0.0
	for k in range(1, pts.size()):
		var a: Vector3 = pts[k - 1]; var b: Vector3 = pts[k]
		s += Vector2(b.x - a.x, b.z - a.z).length() / walk_speed() + absf(b.y - a.y) * (CLIMB * (0.5 if rush else 1.0))
		if _gappy(a, b): s += GAPPY * (0.25 if rush else 1.0)
	return s

var rush := _args.has("--flow-rush")
func walk_speed() -> float:
	return 8.0 if rush else WALK

func goal(z: Dictionary) -> Vector3:
	var c: Vector2 = z.rect.get_center()
	return Vector3(c.x, float(z.get("y", 0.0)), c.y)

func _gappy(a: Vector3, b: Vector3) -> bool:
	var space := Game.level.get_world_3d().direct_space_state
	var n := maxi(1, int(Vector2(b.x - a.x, b.z - a.z).length() / 2.0))
	var miss := 0
	for k in n:
		var p := a.lerp(b, (k + 0.5) / n)
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, maxf(a.y, b.y) + 3.0, p.z), Vector3(p.x, minf(a.y, b.y) - 12.0, p.z), 1)
		if space.intersect_ray(q).is_empty(): miss += 1
	return float(miss) / n > 0.4

# ---------------------------------------------------------------- report
func _report() -> void:
	if _done: return
	_done = true
	var lines := PackedStringArray()
	lines.append("[flow] %-3s %-14s %-8s %7s %7s %7s %6s %6s %6s %6s %6s %5s %4s" % ["#", "zone", "kind", "travel", "zone", "fight", "cut", "beat", "talk", "lock", "dead", "lines", "lag"])
	var tot := { travel = 0.0, zone = 0.0, fight = 0.0, cut = 0.0, beat = 0.0, talk = 0.0, lock = 0.0, quiet = 0.0, lines = 0, lag = 0 }
	var keys := rows.keys(); keys.sort()
	for i in keys:
		var r: Dictionary = rows[i]
		lines.append("[flow] %-3d %-14s %-8s %7.1f %7.1f %7.1f %6.1f %6.1f %6.1f %6.1f %6.1f %5d %4d" % [i, r.id, r.kind, r.travel, r.zone,
			r.fight, r.cut, r.beat, r.talk, r.lock, r.quiet, r.lines, r.lag])
		for k in tot: tot[k] += r[k]
	lines.append("[flow] TOTAL %.1f s (%.1f min): travel %.1f, in zones %.1f, fighting %.1f, cutscenes %.1f, beats %.1f, talk %.1f, locked %.1f, dead %.1f; %d lines, %d stacked (> %.0f s late), deepest voice queue %d" % [
		tot.travel + tot.zone, (tot.travel + tot.zone) / 60.0, tot.travel, tot.zone, tot.fight, tot.cut, tot.beat, tot.talk, tot.lock, tot.quiet,
		tot.lines, tot.lag, LAG, max_queue])
	if not _chain.is_empty(): chains.append(_chain); _chain = []
	var ch := chains.duplicate()
	ch.sort_custom(func(a, b): return float(a[2]) - float(a[0]) > float(b[2]) - float(b[0]))
	for c in ch.slice(0, 4):
		lines.append("[flow] fight chain %.0f s long (%.0f s fighting) from %.0f s: %s" % [float(c[2]) - float(c[0]), c[1], c[0], " > ".join(c[3])])
	var sb: Node = Game.main.get_node_or_null("StoryBeats") if Game.main else null
	if sb and sb.get("beats") is Array:
		var fired := []; var missed := []
		for b in sb.beats: (fired if sb.seen(b.id) else missed).append(b.id)
		lines.append("[flow] story beats fired %s, missed %s" % [fired, missed])
	if pace: lines.append("[flow] park493 %s" % str(preload("res://scripts/level/misc493/park493.gd").stats))
	for l in lags: lines.append("[flow] late line %7.1f %-12s %-28s %.1f s" % [l[0], l[1], l[2], l[3]])
	for l in lines: print(l)
	var f := FileAccess.open("user://flow_%s.txt" % Game.SAVE_PATH.get_file().get_basename(), FileAccess.WRITE)
	if f:
		for l in lines: f.store_line(l)
