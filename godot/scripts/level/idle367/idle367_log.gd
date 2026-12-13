extends Node
## idle367 logger (`--idle367-log=<dir>/<tag>`, `--idle367-secs=N` quits after N s). Every level 1 bot (and each Work Crew
## member) on every physics tick, after the bots and botmove355 have moved and drawn it, split by foes228's awareness phase
## (0 unaware, 1 the notice beat, 2 fighting; crew members take their crew's)
## (a fighting bot with Vesk over 25 m away counts as out of combat). What is drawn: the body's travel and the shown head / model yaw.
##   FROZEN      unaware or out of combat, shown within 40 m of Vesk: no travel (< 0.05 m/s) and the shown yaw turning
##               < 4 deg/s for 1.5 s (each time it starts). FROZEN_S is the bot-seconds of it.
##   SPIN        shown yaw turning over 300 deg/s for 0.15 s while it travels under 0.5 m/s (each time).
##   SYNC        an unaware bot starting or stopping to move (its speed smoothed over 0.15 s, over 0.45 / under 0.3 m/s) within
##               0.12 s of another of its kind within 20 m doing the same.
##               MOVES counts all its starts and stops (the share).
##   STEP        pairs of unaware bots of a kind within 20 m that both move: pair-seconds and the mean cosine of their
##               velocities (near 1 = moving the same way at once, in step; near 0 = each on its own).
##   SNAP        on the beat (0 -> 1) or the engage (1 -> 2): the shown yaw jumping over 25 deg in one tick, or the
##               travel speed jumping over 3 m/s in one tick.
##   AGGRO       per bot: seconds from landing to fighting, and why (sight distance at that moment).
## Writes <tag>.events.tsv and <tag>.summary.txt (per kind).
const F228 := preload("res://scripts/level/foes228/foes228.gd")
var out := ""
var secs_cap := 0.0
var t := 0.0
var f_ev: FileAccess
var rec := {}                  # bot -> record
var kinds := {}                # kind -> stats
var moves: Array = []          # [t, kind, pos, starting]
var sum_t := 30.0
var vel_now: Array = []       # this tick: [kind, pos, velocity] of unaware bots that move

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--idle367-log="): out = a.substr(14)
		if a.begins_with("--idle367-secs="): secs_cap = a.substr(15).to_float()
	if out == "": queue_free(); return
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	f_ev = FileAccess.open(out + ".events.tsv", FileAccess.WRITE)
	f_ev.store_line("t\tkind\tevent\tbot\tdetail\tvesk_d")
	process_physics_priority = 2000
	process_mode = Node.PROCESS_MODE_PAUSABLE

func _ks(k: String) -> Dictionary:
	if not kinds.has(k):
		kinds[k] = {n = 0, unaware_s = 0.0, beat_s = 0.0, fight_s = 0.0, away_s = 0.0, FROZEN = 0, FROZEN_S = 0.0, SPIN = 0, SPIN_S = 0.0,
			SYNC = 0, MOVES = 0, SNAP = 0, pair_s = 0.0, cos_sum = 0.0, aggro = [], aggro_d = [], travel_unaware = 0.0, turn_unaware = 0.0}
	return kinds[k]

func _ev(k: String, e: String, id: String, d: String, vd: float) -> void:
	f_ev.store_line("%.2f\t%s\t%s\t%s\t%s\t%.1f" % [t, k, e, id, d, vd])

func _process(dt: float) -> void:
	if f_ev == null: return
	sum_t -= dt
	if sum_t <= 0.0: sum_t = 30.0; _summary(); f_ev.flush()

func _physics_process(dt: float) -> void:
	if f_ev == null: return
	t += dt
	if secs_cap > 0.0 and t > secs_cap: _summary(); f_ev.flush(); get_tree().quit(); return
	var pl: Node3D = Game.player
	if pl == null or not is_instance_valid(pl): return
	var pp := pl.global_position
	var crew_of := {}
	for c in get_tree().get_nodes_in_group("crews"):
		var ms = c.get("members")
		if ms is Array:
			for m in ms: if is_instance_valid(m): crew_of[m] = c
	vel_now.clear()
	for b in get_tree().get_nodes_in_group("bots"):
		if not (b is Node3D) or not b.is_inside_tree() or b.get("dead") == true: continue
		_bot(b, crew_of.get(b), pp, dt)
	# STEP: pairs of unaware bots of a kind within 20 m, both moving: how alike their moves are (cosine of the velocities)
	for i in vel_now.size():
		for j in range(i + 1, vel_now.size()):
			var a: Array = vel_now[i]; var c: Array = vel_now[j]
			if a[0] != c[0] or (a[1] as Vector3).distance_to(c[1]) > 20.0: continue
			var ks := _ks(a[0])
			ks.pair_s += dt
			ks.cos_sum += (a[2] as Vector3).normalized().dot((c[2] as Vector3).normalized()) * dt
	for b in rec.keys():
		if not is_instance_valid(b) or b.get("dead") == true: rec.erase(b)
	while moves.size() > 0 and t - float(moves[0][0]) > 0.3: moves.pop_front()

func _vis(b: Node3D) -> Node3D:
	var c = b.get("cap")
	if c is Node3D and is_instance_valid(c): return c
	var m = b.get("model")
	if m is Node3D and is_instance_valid(m): return m
	return b

func _yaw(n: Node3D) -> float:
	var z := n.global_transform.basis.z
	return atan2(z.x, z.z)

func _bot(b: Node3D, crew: Node, pp: Vector3, dt: float) -> void:
	var sc = b.get_script()
	var kind: String = String(sc.resource_path.get_file().get_basename()).trim_prefix("enemy_") if sc else "bot"
	if b.get("plated") == true: kind = "plated"
	var host: Node = crew if crew != null else b
	var ph := -1
	if host.has_meta("f228"): ph = int((host.get_meta("f228") as Dictionary).ph)
	var r: Dictionary = rec.get(b, {})
	var pos := b.global_position
	var vis := _vis(b)
	var yaw := _yaw(vis)
	var vd := Vector2(pos.x - pp.x, pos.z - pp.z).length()
	var id := "%s#%d" % [kind, b.get_instance_id() % 100000]
	if r.is_empty():
		r = {pos = pos, yaw = yaw, ph = ph, born = t, still = 0.0, frz = false, spin = 0.0, spun = false, moving = false, v = 0.0, landed = false}
		rec[b] = r
		_ks(kind).n += 1
		return
	var ks := _ks(kind)
	var v := Vector2(pos.x - (r.pos as Vector3).x, pos.z - (r.pos as Vector3).z).length() / dt
	if v > 40.0: v = 0.0                     # placed, not travelled
	var w := absf(angle_difference(float(r.yaw), yaw)) / dt
	var away: bool = ph == 2 and vd > 25.0
	var idle: bool = ph == 0 or away
	if ph == 0: ks.unaware_s += dt
	elif ph == 1: ks.beat_s += dt
	elif ph == 2: ks.fight_s += dt
	if away: ks.away_s += dt
	if ph == 0: ks.travel_unaware += v * dt; ks.turn_unaware += rad_to_deg(w) * dt
	# FROZEN
	if idle and vd < 40.0 and b.is_visible_in_tree():
		if v < 0.05 and rad_to_deg(w) < 4.0:
			r.still += dt
			if r.still > 1.5:
				ks.FROZEN_S += dt
				if not r.frz: r.frz = true; ks.FROZEN += 1; _ev(kind, "FROZEN", id, "ph %d" % ph, vd)
		else: r.still = 0.0; r.frz = false
	else: r.still = 0.0; r.frz = false
	# SPIN
	if rad_to_deg(w) > 300.0 and v < 0.5:
		r.spin += dt
		if r.spin > 0.15:
			ks.SPIN_S += dt
			if not r.spun: r.spun = true; ks.SPIN += 1; _ev(kind, "SPIN", id, "ph %d w %.0f" % [ph, rad_to_deg(w)], vd)
	else: r.spin = 0.0; r.spun = false
	# SYNC (unaware)
	r.vs = lerpf(float(r.get("vs", 0.0)), v, 1.0 - exp(-dt / 0.15))      # (smoothed: a stop is a stop, not one slow tick)
	var mv: bool = float(r.vs) > (0.3 if r.moving else 0.45)
	if ph == 0 and mv != bool(r.moving):
		ks.MOVES += 1
		for m in moves:
			if m[1] == kind and bool(m[3]) == mv and absf(t - float(m[0])) <= 0.12 and (m[2] as Vector3).distance_to(pos) < 20.0 and m[4] != id:
				ks.SYNC += 1; _ev(kind, "SYNC", id, "with %s" % m[4], vd); break
		moves.append([t, kind, pos, mv, id])
	r.moving = mv
	if ph == 0 and float(r.vs) > 0.2:
		var vv: Vector3 = (pos - (r.pos as Vector3)) / dt; vv.y = 0.0
		if vv.length() > 0.05: vel_now.append([kind, pos, vv])
	# SNAP at the beat / engage
	if ph != int(r.ph) and int(r.ph) >= 0:
		r.snap_w = 0.25
		if ph == 2:
			ks.aggro.append(t - float(r.born)); ks.aggro_d.append(vd)
			_ev(kind, "AGGRO", id, "%.2f s after spawn" % (t - float(r.born)), vd)
	if float(r.get("snap_w", 0.0)) > 0.0:
		r.snap_w = float(r.snap_w) - dt
		var dy := rad_to_deg(absf(angle_difference(float(r.yaw), yaw)))
		var dv := absf(v - float(r.v))
		if (dy > 25.0 or dv > 3.0) and not r.get("snapped", false):
			r.snapped = true; ks.SNAP += 1; _ev(kind, "SNAP", id, "ph %d->%d yaw %.0f deg dv %.1f" % [int(r.ph), ph, dy, dv], vd)
	else: r.snapped = false
	r.pos = pos; r.yaw = yaw; r.ph = ph; r.v = v

func _summary() -> void:
	var f := FileAccess.open(out + ".summary.txt", FileAccess.WRITE)
	f.store_line("kind\tn\tunaware_s\tbeat_s\tfight_s\taway_s\tFROZEN\tFROZEN_S\tSPIN\tSPIN_S\tSYNC\tMOVES\tSNAP\taggro_n\taggro_med_s\taggro_d_med\ttravel_unaware_m\tturn_unaware_deg\tstep_pair_s\tstep_cos")
	var ks := kinds.keys(); ks.sort()
	for k in ks:
		var s: Dictionary = kinds[k]
		var ag: Array = (s.aggro as Array).duplicate(); ag.sort()
		var ad: Array = (s.aggro_d as Array).duplicate(); ad.sort()
		f.store_line("%s\t%d\t%.1f\t%.1f\t%.1f\t%.1f\t%d\t%.1f\t%d\t%.1f\t%d\t%d\t%d\t%d\t%.2f\t%.1f\t%.1f\t%.0f\t%.1f\t%.2f" % [k, s.n, s.unaware_s, s.beat_s, s.fight_s, s.away_s,
			s.FROZEN, s.FROZEN_S, s.SPIN, s.SPIN_S, s.SYNC, s.MOVES, s.SNAP, ag.size(), ag[ag.size() / 2] if ag.size() > 0 else -1.0,
			ad[ad.size() / 2] if ad.size() > 0 else -1.0, s.travel_unaware, s.turn_unaware, s.pair_s, s.cos_sum / maxf(s.pair_s, 0.001)])
	f.close()
