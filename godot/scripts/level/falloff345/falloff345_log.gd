extends Node
## falloff345 logger + forcer (dev). `--falloff345-log [--falloff345-tag=<t>] [--falloff345-force=all|none|knock,edge,gap,roof,inside,under]
## [--falloff345-every=<s>] [--falloff345-max=<n>]`. Run with an enemy-test fight (`--enemy-test=zone --story-from=<z> --et-bot`,
## or `--enemy-test=skirmish --at=<route> --et-bot`).
## Every `every` seconds (default 9) of a running fight it takes one live bot and puts it somewhere bad, cycling the modes:
##   knock   a heavy-hit shove (as hit_react's stagger: knocked_t, ledge_pos) at the nearest drop
##   edge    set down just past a deck edge, no knock (it slid or was pushed off by something else)
##   gap     dropped into a gap inside the fight rect (no floor within 6 m below)
##   roof    set on a roof / deck 3 m+ above the fight floor
##   inside  put inside a solid prop (layer 1)
##   under   put 3 m under the fight floor (under the slab / world)
## Hornets only get inside / under / roof. Each bot (forced or not) is watched: "in play" = on its fight floor (within 2.2 m of the
## height it first stood at, in its zone rect grown 2 m) and not inside a solid; hornets: in the rect grown 6 m and between its
## floor - 1 m and + 14 m. Logged per forced bot: how it ended (killed by Vesk / self-destruct / back in play / still out),
## seconds out of play, whether its sprockets paid. "wait" = seconds the fight had only out-of-play bots left (what stalls it).
## "[falloff345-sum]" lines every 10 s and at exit (a timed-out run never runs _exit_tree).

const STEP := 0.25
const MODES := ["knock", "edge", "gap", "roof", "inside", "under"]
const FLY_MODES := ["inside", "under", "roof"]

static var _args := OS.get_cmdline_user_args()
var tag := "run"
var modes: Array = MODES.duplicate()
var every := 9.0
var max_n := 99
var acc := 0.0
var t := 0.0
var fight_t := 0.0
var next_force := 6.0
var mode_i := 0
var fly_i := 0
var rng := RandomNumberGenerator.new()
var track := {}       # id -> {bot, kind, fy, home, rect, forced, mode, t0, oop, oop_run, nuts, ended, fl}
var forced := 0
var ended: Array = []  # dicts
var wait_s := 0.0
var wait_max := 0.0
var wait_run := 0.0
var cand := {}         # rect key -> {floor, roof, gap, edge, inside}
var sum_t := 0.0
var nat_oop := 0       # unforced bots that went out of play > 3 s
var nat_list: Array = []
var falls_hr := 0
var kill_self := 0
var kill_vesk := 0

func _ready() -> void:
	rng.seed = 345
	for a in _args:
		if a.begins_with("--falloff345-tag="): tag = a.substr(17)
		elif a.begins_with("--falloff345-force="):
			var s := a.substr(19)
			modes = [] if s == "none" else MODES.duplicate() if s == "all" else Array(s.split(","))
		elif a.begins_with("--falloff345-every="): every = float(a.substr(19))
		elif a.begins_with("--falloff345-max="): max_n = int(a.substr(17))
		elif a.begins_with("--falloff345-seed="): rng.seed = int(a.substr(18))
		elif a.begins_with("--falloff345-first="): next_force = float(a.substr(19))
	mode_i = rng.randi() % MODES.size()
	Game.bot_killed.connect(_on_kill)
	print("[falloff345] logger on, tag %s, modes %s, every %.0f s, fix %s" % [tag, modes, every, "off" if _args.has("--no-falloff345") else "on"])

func _space() -> PhysicsDirectSpaceState3D:
	return get_viewport().get_world_3d().direct_space_state

func _ray(a: Vector3, b: Vector3, ex: Array = []) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b); q.collision_mask = 1; q.exclude = ex
	return _space().intersect_ray(q)

func _solid_at(p: Vector3, ex: Array = []) -> bool:
	var q := PhysicsPointQueryParameters3D.new(); q.position = p; q.collision_mask = 1; q.exclude = ex
	return not _space().intersect_point(q, 1).is_empty()

## the live fight's bots (story fight, route skirmish, or every bot for the boss / test modes)
func _fight() -> Array:
	var st: Node = Game.story
	if st and st.get("active") and st.index >= 0 and st.index < st.zones.size() and (st.zones[st.index] as Dictionary).get("kind", "") in ["", "activate"]:
		var out: Array = []
		for b in st.alive:
			if not is_instance_valid(b) or b.dead: continue
			if b.get("members") is Array:
				for m in b.members: if is_instance_valid(m) and not m.dead: out.append(m)
			else: out.append(b)
		if not out.is_empty(): return out
	var rs: Node = Game.main.get_node_or_null("RouteSkirmish") if Game.main else null
	if rs and not (rs.get("active") as Dictionary).is_empty():
		return ((rs.active as Dictionary).bots as Array).filter(func(b): return is_instance_valid(b) and not b.dead)
	return get_tree().get_nodes_in_group("bots").filter(func(b): return not b.dead and b is CharacterBody3D)

func _physics_process(dt: float) -> void:
	acc += dt
	if acc < STEP: return
	var step := acc; acc = 0.0
	t += step
	if Game.player == null or Game.input_locked: return
	var fight := _fight()
	var live := {}
	for b in get_tree().get_nodes_in_group("bots"):
		if not (b is CharacterBody3D) or b.dead: continue
		var id: int = b.get_instance_id()
		live[id] = true
		var e: Dictionary = track.get(id, {})
		if e.is_empty():
			if not b.is_on_floor() and b.get("flier") != true: continue     # wait for it to land (drop-ins)
			var z: Rect2 = b.get("zone") if b.get("zone") is Rect2 and (b.get("zone") as Rect2).size.x > 0.0 else Rect2(b.global_position.x - 8, b.global_position.z - 8, 16, 16)
			var fy: float = preload("res://scripts/level/falloff345/falloff345.gd").home_y(b)
			if is_nan(fy): continue
			e = { bot = b, kind = b.kind(), fy = fy, rect = z, forced = false, mode = "", t0 = t, oop = 0.0, oop_run = 0.0, nuts = int(b.nuts),
				fl = b.get("flier") == true, from = Vector3.ZERO, spot = Vector3.ZERO, ended = false, back_t = 0.0, worst = 0.0 }
			track[id] = e
		e.nuts = int(b.nuts)
		var ok := _in_play(b, e)
		if ok:
			e.oop_run = 0.0
			if e.forced and not e.ended:
				e.back_t += step
				if e.back_t >= 2.0 and t - e.t0 >= 4.0: _end(e, "back", b.global_position)
		else:
			e.oop += step; e.oop_run += step; e.back_t = 0.0
			e.worst = maxf(e.worst, e.oop_run)
			if not e.forced and e.oop_run >= 3.0 and not e.has("nat"):
				e.nat = true; nat_oop += 1
				nat_list.append("%s@%s" % [e.kind, b.global_position.snapped(Vector3(0.1, 0.1, 0.1))])
				print("[falloff345] natural out-of-play %s at %s (floor %.1f)" % [e.kind, b.global_position.snapped(Vector3(0.1, 0.1, 0.1)), e.fy])
	for id in track.keys():
		if not live.has(id):
			var e: Dictionary = track[id]
			if e.forced and not e.ended and not is_instance_valid(e.bot): _end(e, "freed", e.spot)
			if not e.forced or e.ended: track.erase(id)
	# the fight waits on nobody it can reach
	if not fight.is_empty():
		fight_t += step
		var all_out := true
		for b in fight:
			var e: Dictionary = track.get(b.get_instance_id(), {})
			if e.is_empty() or e.oop_run < 1.0: all_out = false; break
		if all_out:
			wait_s += step; wait_run += step; wait_max = maxf(wait_max, wait_run)
		else: wait_run = 0.0
		if fight_t >= next_force and forced < max_n and not modes.is_empty():
			next_force = fight_t + every
			_force(fight)
	sum_t += step
	if sum_t >= 10.0: sum_t = 0.0; _sum("")

func _in_play(b: CharacterBody3D, e: Dictionary) -> bool:
	var p := b.global_position
	var c: Vector3 = b.center() if b.has_method("center") else p + Vector3(0, 0.5, 0)
	if _solid_at(c, [b.get_rid()]): return false
	var r: Rect2 = e.rect
	if e.fl:
		return r.grow(6.0).has_point(Vector2(p.x, p.z)) and p.y > e.fy - 1.0 and p.y < e.fy + 20.0
	return r.grow(2.0).has_point(Vector2(p.x, p.z)) and absf(p.y - e.fy) < 2.2

func _on_kill(b: Node, pos: Vector3, _k: String) -> void:
	var e: Dictionary = track.get(b.get_instance_id(), {})
	var sd: bool = b.has_meta(&"self_destruct")
	if sd: kill_self += 1
	else: kill_vesk += 1
	if b.has_meta("hr_fell"): falls_hr += 1
	if e.is_empty(): return
	e.sd = sd
	# paid: die() drops the sprockets unless it was a self-destruct; hit_react's ledge fall drops them at the ledge first (nuts -> 0)
	e.paid = (not sd) or (e.nuts > 0 and int(b.nuts) == 0)
	e.nuts_at = e.nuts
	if e.forced and not e.ended: _end(e, "dead_self" if sd else "dead_kill", pos)
	elif not e.forced and e.get("nat", false):
		print("[falloff345] natural-ended %s %s oop %.1f s at %s" % [e.kind, "self" if sd else "kill", e.oop, pos.snapped(Vector3(0.1, 0.1, 0.1))])

func _end(e: Dictionary, how: String, at: Vector3) -> void:
	e.ended = true
	var paid := "-" if not how.begins_with("dead") else ("paid" if e.get("paid", false) else "LOST" if at.y < e.fy - 4.0 else "none (own blast)")
	ended.append({ mode = e.mode, kind = e.kind, how = how, oop = e.oop, worst = e.worst, t = t - e.t0, paid = paid })
	print("[falloff345] end %s %s -> %s after %.1f s (out of play %.1f s, longest %.1f) sprockets %s at %s" % [e.kind, e.mode, how, t - e.t0, e.oop, e.worst, paid, at.snapped(Vector3(0.1, 0.1, 0.1))])

## ---- forcing ----
func _cands(r: Rect2, fy: float) -> Dictionary:
	var key := "%s|%.1f" % [r, fy]
	if cand.has(key): return cand[key]
	var c := { floor = [], roof = [], gap = [], edge = [], inside = [] }
	var area := r.grow(10.0)
	var floors: Array = []
	for i in 2400:
		var x := rng.randf_range(area.position.x, area.end.x)
		var z := rng.randf_range(area.position.y, area.end.y)
		var top := Vector3(x, fy + 22.0, z)
		var h := _ray(top, Vector3(x, fy - 12.0, z))
		var inr := r.has_point(Vector2(x, z))
		var inb := r.grow(-0.7).has_point(Vector2(x, z))     # where a ground bot can be (clamp_to_zone keeps it 0.6 m in)
		if h.is_empty() or h.position.y < fy - 2.5:     # a drop of 2.5 m+ (a lower deck counts: a bot can't climb back)
			if inb:
				c.gap.append(Vector3(x, fy + 1.0, z))
				c.edge.append(Vector3(x, fy + 0.6, z))     # (filtered below: next to a floor point)
		elif absf(h.position.y - fy) < 0.8 and h.normal.y > 0.8:
			if inr: floors.append(h.position)
		elif h.position.y > fy + 3.0 and h.position.y < fy + 16.0 and h.normal.y > 0.8 and inb:
			c.roof.append(h.position + Vector3(0, 0.3, 0))
		if inr:
			var ip := Vector3(x, fy + 0.8, z)
			if _solid_at(ip) and _solid_at(ip + Vector3(0, 0.4, 0)): c.inside.append(ip)
	c.floor = floors
	var edges: Array = []
	for g in c.edge:
		for f in floors:
			if Vector2(g.x - f.x, g.z - f.z).length() < 2.2: edges.append({ at = g, from = f }); break
	c.edge = edges
	cand[key] = c
	print("[falloff345] spots near %s y %.1f: floor %d roof %d gap %d edge %d inside %d" % [r, fy, floors.size(), c.roof.size(), c.gap.size(), edges.size(), c.inside.size()])
	return c

func _force(fight: Array) -> void:
	var picks := fight.filter(func(b): return track.has(b.get_instance_id()) and not track[b.get_instance_id()].forced and b.kind() != "chief" and b.get("state") != "fuse")
	if picks.is_empty(): return
	var b: CharacterBody3D = picks[rng.randi() % picks.size()]
	var e: Dictionary = track[b.get_instance_id()]
	var c := _cands(e.rect, e.fy)
	var md := ""
	var ms: Array = modes.filter(func(m): return m in FLY_MODES) if e.fl else modes
	for k in ms.size():
		var m: String = ms[((fly_i if e.fl else mode_i) + k) % ms.size()]
		var key: String = "edge" if m == "knock" else m
		if key == "under": key = "floor"
		if (c[key] as Array).is_empty(): continue
		md = m
		if e.fl: fly_i = (fly_i + k + 1) % ms.size()
		else: mode_i = (mode_i + k + 1) % ms.size()
		break
	if md == "": return
	var from := b.global_position
	var at := Vector3.ZERO
	match md:
		"knock":
			var best: Dictionary = {}; var bd := INF
			for ed in c.edge:
				var d: float = (ed.from - from).length()
				if d < bd: bd = d; best = ed
			var dir: Vector3 = best.at - best.from; dir.y = 0; dir = dir.normalized()
			b.global_position = best.from + Vector3(0, 0.2, 0) - dir * 0.6
			b.velocity = dir * 9.0 + Vector3(0, 3.0, 0)
			if "knocked_t" in b: b.knocked_t = 1.8
			if "ledge_pos" in b: b.ledge_pos = b.global_position
			b.stun = maxf(b.stun, 0.4)
			at = b.global_position
		"edge":
			var ed: Dictionary = c.edge[rng.randi() % c.edge.size()]
			var dir: Vector3 = ed.at - ed.from; dir.y = 0; dir = dir.normalized()
			at = ed.at
			b.global_position = at; b.velocity = dir * 1.5
		"gap":
			at = c.gap[rng.randi() % c.gap.size()]; b.global_position = at; b.velocity = Vector3.ZERO
		"roof":
			at = c.roof[rng.randi() % c.roof.size()]; b.global_position = at; b.velocity = Vector3.ZERO
		"inside":
			at = c.inside[rng.randi() % c.inside.size()]
			b.global_position = at - (b.center() - b.global_position if b.has_method("center") else Vector3.ZERO); b.velocity = Vector3.ZERO
		"under":
			var f: Vector3 = c.floor[rng.randi() % c.floor.size()]
			at = f - Vector3(0, 3.0, 0); b.global_position = at; b.velocity = Vector3.ZERO
	forced += 1
	e.forced = true; e.mode = md; e.t0 = t; e.from = from; e.spot = at; e.oop = 0.0; e.worst = 0.0; e.back_t = 0.0
	print("[falloff345] force %s %s at %s (from %s, floor %.1f, %d live)" % [e.kind, md, at.snapped(Vector3(0.1, 0.1, 0.1)), from.snapped(Vector3(0.1, 0.1, 0.1)), e.fy, fight.size()])

func _sum(why: String) -> void:
	var open := 0
	var open_l: Array = []
	for id in track:
		var e: Dictionary = track[id]
		if e.forced and not e.ended:
			open += 1
			open_l.append("%s/%s oop %.0f at %s" % [e.kind, e.mode, e.oop, (e.bot.global_position if is_instance_valid(e.bot) else e.spot).snapped(Vector3(0.1, 0.1, 0.1))])
	var hows := {}
	var lost := 0
	var stall := 0
	for d in ended:
		hows[d.how] = int(hows.get(d.how, 0)) + 1
		if d.paid == "LOST": lost += 1
		if d.worst >= 20.0: stall += 1
	for id in track:
		var e: Dictionary = track[id]
		if e.forced and not e.ended and e.oop_run >= 20.0: stall += 1
	var fx: Node = Game.main.get_node_or_null("Level/Falloff345") if Game.main else null
	if fx == null: fx = get_parent().get_node_or_null("Falloff345")
	print("[falloff345-sum] fix puts %d kills %d" % [int(fx.puts) if fx else -1, int(fx.kills) if fx else -1])
	print("[falloff345-sum] %s tag %s t %.0f fight_t %.0f forced %d ended %s open %d %s stalls %d lost_pay %d wait %.1f wait_max %.1f natural %d kills vesk %d self %d hr_falls %d" % [why,
		tag, t, fight_t, forced, hows, open, open_l, stall, lost, wait_s, wait_max, nat_oop, kill_vesk, kill_self, falls_hr])

func _exit_tree() -> void:
	_sum("exit")
