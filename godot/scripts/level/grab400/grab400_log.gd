extends Node
## grab400 logger (`--grab400-log=<tsv>`, `--grab400-tag=`). Passive in any run (bot zone fights: --enemy-test=zone --story-from=<zone> --et-bot),
## and with `--grab400-drive=placed` (use --liberate=all --no-bots --no-title --no-cutscenes) it runs Vesk past every sprocket laid in the
## level (DocksAnim, GardenLife, TerraceLife, MastFX), along chains of them, at run speed (8.4 m/s) and a side offset that cycles 0 / 1 / 1.5 / 2 m.
## Rows (tab separated, first column the row type):
##   drop    one per dropped pickup (combat.pickups): kind, pull start distance, Vesk's speed then, time to collect, lost ground while pulled
##           (outrun), angle swept round Vesk (orbit > 300 deg), stall (pulled, slower than 1 m/s for 0.3 s), overshoot (came inside 1 m then
##           went 0.8 m further out), outcome; for a cell / ammo that came to rest: inside a solid, no floor under it, narrow floor (rail),
##           floor far below Vesk's ground.
##   collect one per sprocket gain (Game.nuts_changed): process frames from the gain to the sound, to the HUD's first digit change and
##           to its last, and the time the last HUD flyer lands.
##   streak  one per run of heard collect sounds (gap under 600 ms): notes, collects, notes that went down in pitch, the same pitch twice,
##           top pitch.
##   placed  one per laid sprocket in the driver: owner, chain, offset, nearest pass (m), taken.
## A SUMMARY row ends the file (rewritten every 5 s, so a timeout still leaves a file).
const G := preload("res://scripts/level/grab400/grab400.gd")
var out := ""
var tag := "x"
var rows: Array = []
var _drops := {}          # node instance id -> record
var _gains: Array = []    # open collect records
var _shown_prev := 0
var _flush_t := 0.0
var _vel := Vector3.ZERO
var _prev_pp := Vector3.ZERO
var _sum := { drops = 0, collected = 0, lost = 0, outrun = 0, orbit = 0, stall = 0, overshoot = 0, rest = 0, rest_bad = 0,
	gains = 0, snd_same = 0, snd_lag = 0, hud_first = 0, hud_done = 0, flyer = 0.0, streaks = 0, notes = 0, down = 0, same = 0 }
var _snd_i := 0
var _streak: Array = []

func _ready() -> void:
	process_priority = 400
	G.LOG = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--grab400-log="): out = a.substr(14)
		elif a.begins_with("--grab400-tag="): tag = a.substr(14)
	Game.nuts_changed.connect(_on_nuts)
	var drive := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--grab400-drive="): drive = a.substr(16)
	if drive == "placed": _drive_placed.call_deferred()

func _row(a: Array) -> void:
	var s: Array = [a[0], tag]
	for i in range(1, a.size()): s.append(str(a[i]))
	rows.append("\t".join(s))

# ---------------------------------------------------------------- collect timing
var _hud_last := -1
func _on_nuts(total: int) -> void:
	if _hud_last >= 0 and total > _hud_last:
		# the HUD's flyers (hud._spawn_flyers): one per 5, at most 3 (hud93) or 8, 0.05 s apart, 0.55 s each
		var h = Game.hud
		var cap := 3 if h and h.get("h93") != null else 8
		var land := 0.55 + 0.05 * float(mini(cap, maxi(1, (total - _hud_last) / 5)) - 1)
		_gains.append({ f = Engine.get_process_frames(), ms = Time.get_ticks_msec(), gain = total - _hud_last, total = total, snd = -1, first = -1, done = -1, land = land, t = 0.0 })
	_hud_last = total

func _process(dt: float) -> void:
	var fr := Engine.get_process_frames()
	# heard notes since last frame
	while _snd_i < G.snd_log.size():
		var e: Array = G.snd_log[_snd_i]; _snd_i += 1
		for g in _gains:
			if int(g.snd) < 0 and int(e[0]) >= int(g.f): g.snd = int(e[0]); break
		if not _streak.is_empty() and int(e[1]) - int(_streak[-1][1]) >= G.WINDOW: _end_streak()
		_streak.append(e)
	if not _streak.is_empty() and Time.get_ticks_msec() - int(_streak[-1][1]) >= G.WINDOW: _end_streak()
	# HUD digits
	var h = Game.hud
	var shown := int(round(float(h.nut_shown))) if h and "nut_shown" in h else 0
	for i in range(_gains.size() - 1, -1, -1):
		var g: Dictionary = _gains[i]
		g.t += dt
		if int(g.first) < 0 and shown != _shown_prev and fr >= int(g.f): g.first = fr
		if int(g.done) < 0 and shown >= int(g.total): g.done = fr; g.done_t = g.t
		if (int(g.done) >= 0 and int(g.snd) >= 0) or g.t > 3.0:
			_sum.gains += 1
			var sl := int(g.snd) - int(g.f) if int(g.snd) >= 0 else -1
			if sl == 0: _sum.snd_same += 1
			elif sl > 0: _sum.snd_lag += 1
			var hf := int(g.first) - int(g.f) if int(g.first) >= 0 else -1
			var hd := float(g.get("done_t", -1.0))
			_sum.hud_first += hf; _sum.hud_done += hd; _sum.flyer += float(g.land)
			_row(["collect", g.gain, sl, hf, "%.2f" % hd, "%.2f" % float(g.land)])
			_gains.remove_at(i)
	_shown_prev = shown
	_flush_t += dt
	if _flush_t > 5.0: _flush_t = 0.0; _flush()

func _end_streak() -> void:
	var n := _streak.size()
	var down := 0; var same := 0; var top := 0.0
	for i in n:
		top = maxf(top, float(_streak[i][2]))
		if i > 0:
			var a := float(_streak[i - 1][2]); var b := float(_streak[i][2])
			if b < a - 0.015: down += 1
			elif absf(b - a) <= 0.015: same += 1
	if n >= 2:
		_sum.streaks += 1; _sum.notes += n; _sum.down += down; _sum.same += same
		_row(["streak", n, down, same, "%.2f" % top])
	_streak.clear()

# ---------------------------------------------------------------- dropped pickups
func _physics_process(dt: float) -> void:
	var pl = Game.player; var cb = Game.combat
	if pl == null or cb == null: return
	var pp: Vector3 = pl.global_position
	_vel = (pp - _prev_pp) / maxf(dt, 1e-4); _prev_pp = pp
	var target := pp + Vector3(0, 0.8, 0)
	var seen := {}
	for p in cb.pickups:
		if not is_instance_valid(p.node): continue
		var id: int = p.node.get_instance_id(); seen[id] = true
		var pos: Vector3 = p.node.global_position
		var d := pos.distance_to(target)
		if not _drops.has(id):
			_drops[id] = { kind = p.kind, t = 0.0, y0 = pos.y, pull = -1.0, pd = 0.0, ps = 0.0, dmin = 1e9, dmax_after = 0.0, ang = 0.0, prev_a = 0.0,
				slow = 0.0, stall = false, over = false, rest = false, rest_t = 0.0, last = pos, lastd = d }
			_sum.drops += 1
		var r: Dictionary = _drops[id]
		r.t += dt
		var pulled: bool = float(p.t) > float(p.get("pull", 0.5)) and (d < (10.0 if p.kind == "nut" else 3.5) * float(cb.magnet) or (p.kind == "nut" and float(p.t) > 2.2))
		if pulled:
			var hv := Vector2(pos.x - target.x, pos.z - target.z)
			var a := hv.angle()
			if float(r.pull) < 0.0:
				r.pull = r.t; r.pd = d; r.ps = Vector2(_vel.x, _vel.z).length(); r.dmin = d; r.prev_a = a
			else:
				r.ang = float(r.ang) + absf(wrapf(a - float(r.prev_a), -PI, PI)) * (1.0 if hv.length() > 0.6 else 0.0); r.prev_a = a
			r.dmax_after = maxf(float(r.dmax_after), d - float(r.pd))
			if d < float(r.dmin): r.dmin = d
			if float(r.dmin) < 1.0 and d > float(r.dmin) + 0.8: r.over = true
			var spd := (pos - (r.last as Vector3)).length() / maxf(dt, 1e-4)
			r.slow = float(r.slow) + dt if spd < 1.0 else 0.0
			if float(r.slow) > 0.3: r.stall = true
		elif p.kind != "nut" and not r.rest:
			var spd2 := (pos - (r.last as Vector3)).length() / maxf(dt, 1e-4)
			r.rest_t = float(r.rest_t) + dt if spd2 < 0.3 else 0.0
			if float(r.rest_t) > 0.5:
				r.rest = true; r.rest_info = _rest_check(pos, pp, pl)
		r.last = pos; r.lastd = d
	for id in _drops.keys():
		if seen.has(id): continue
		var r: Dictionary = _drops[id]
		var got: bool = float(r.lastd) < 1.3
		_close(r, got)
		_drops.erase(id)

func _close(r: Dictionary, got: bool) -> void:
	var outrun: bool = float(r.dmax_after) > 1.5
	var orbit: bool = float(r.ang) > deg_to_rad(300)
	if got: _sum.collected += 1
	else: _sum.lost += 1
	if outrun: _sum.outrun += 1
	if orbit: _sum.orbit += 1
	if r.stall: _sum.stall += 1
	if r.over: _sum.overshoot += 1
	var ri: String = r.get("rest_info", "")
	if r.rest:
		_sum.rest += 1
		if ri != "ok": _sum.rest_bad += 1
	var ttc := (float(r.t) - float(r.pull)) if float(r.pull) >= 0.0 else -1.0
	_row(["drop", r.kind, "%.2f" % float(r.pd), "%.1f" % float(r.ps), "%.2f" % ttc, "%.2f" % float(r.dmax_after), "%d" % int(rad_to_deg(float(r.ang))),
		int(r.stall), int(r.over), "got" if got else "gone", ri])

## place310's rules for where a resting pickup is reachable
func _rest_check(pos: Vector3, pp: Vector3, pl) -> String:
	var sp: PhysicsDirectSpaceState3D = pl.get_world_3d().direct_space_state
	var pq := PhysicsPointQueryParameters3D.new(); pq.position = pos; pq.collision_mask = 1; pq.exclude = [pl.get_rid()]
	if not sp.intersect_point(pq, 1).is_empty(): return "inside"
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 0.2, 0), pos - Vector3(0, 3.0, 0)); q.collision_mask = 1; q.exclude = [pl.get_rid()]
	var h := sp.intersect_ray(q)
	if h.is_empty(): return "nofloor"
	var fy: float = h.position.y
	var miss := 0
	for o in [Vector3(0.45, 0, 0), Vector3(-0.45, 0, 0), Vector3(0, 0, 0.45), Vector3(0, 0, -0.45)]:
		var q2 := PhysicsRayQueryParameters3D.create(pos + o + Vector3(0, 0.2, 0), pos + o - Vector3(0, 0.6, 0)); q2.collision_mask = 1; q2.exclude = [pl.get_rid()]
		var h2 := sp.intersect_ray(q2)
		if h2.is_empty() or absf(float(h2.position.y) - fy) > 0.25: miss += 1
	if miss >= 2: return "narrow"
	if fy < pp.y - 4.0: return "below"
	return "ok"

# ---------------------------------------------------------------- the laid-sprocket driver
func _drive_placed() -> void:
	for i in 200: await get_tree().process_frame
	var pl = Game.player
	pl.set_physics_process(false)
	var offs := [0.0, 1.0, 1.5, 2.0]
	var ci := 0
	for nm in G.OWNERS:
		var o: Node3D = G.owner_of(nm)
		if o == null: print("[grab400] no ", nm); continue
		var left: Array = []
		for s in G.items(o):
			if G.node_of(s) and not s.get("taken", false): left.append(s)
		while not left.is_empty():
			left = left.filter(func(x): return G.node_of(x) != null and not x.get("taken", false))   # some were pulled in by an earlier pass
			if left.is_empty(): break
			# a chain: nearest neighbours within 4 m, level within 1 m
			var ch: Array = [left.pop_front()]
			var grew := true
			while grew:
				grew = false
				var lp: Vector3 = G.node_of(ch[-1]).global_position
				var best := -1; var bd := 4.0
				for k in left.size():
					var w: Vector3 = G.node_of(left[k]).global_position
					if absf(w.y - lp.y) < 1.0 and w.distance_to(lp) < bd: bd = w.distance_to(lp); best = k
				if best >= 0: ch.append(left.pop_at(best)); grew = true
			var off: float = offs[ci % offs.size()]
			await _run_chain(nm, ci, ch, off, float(G.OWNERS[nm]))
			ci += 1
	print("[grab400] placed drive done, %d chains" % ci)
	_flush()
	await get_tree().create_timer(1.0).timeout
	get_tree().quit(0)

func _run_chain(nm: String, ci: int, ch: Array, off: float, up: float) -> void:
	var pl = Game.player
	var pts: Array = []
	for s in ch: pts.append(G.node_of(s).global_position)
	var a: Vector3 = pts[0]; var b: Vector3 = pts[-1]
	var dir := Vector3(b.x - a.x, 0, b.z - a.z)
	dir = dir.normalized() if dir.length() > 0.3 else Vector3(1, 0, 0)
	var side := dir.cross(Vector3.UP).normalized()
	var start := a - dir * 5.0 + side * off
	var length := Vector3(b.x - a.x, 0, b.z - a.z).length() + 10.0
	var near := []; near.resize(ch.size()); near.fill(1e9)
	var x := 0.0
	var feet_y: float = a.y - up
	var lines_before := G.snd_log.size()
	while x < length:
		var p := start + dir * x
		# height follows the nearest sprocket of the chain (chains are level within 1 m per step)
		var ny := feet_y; var nd := 1e9
		for k in ch.size():
			var w: Vector3 = pts[k]
			var hd := Vector2(w.x - p.x, w.z - p.z).length()
			if hd < nd: nd = hd; ny = w.y - up
			near[k] = minf(float(near[k]), hd)
		pl.global_position = Vector3(p.x, ny, p.z); pl.velocity = dir * 8.4
		preload("res://scripts/level/afk301/afk301.gd").last_input = preload("res://scripts/level/afk301/afk301.gd").now()
		await get_tree().process_frame
		x += 8.4 * get_process_delta_time()
	for i in 20: await get_tree().process_frame
	for k in ch.size():
		var s: Dictionary = ch[k]
		var taken: bool = s.get("taken", false) or G.node_of(s) == null or not G.items(G.owner_of(nm)).has(s)
		_row(["placed", nm, ci, off, "%.2f" % float(near[k]), int(taken)])
	print("[grab400] chain %d %s n=%d off=%.1f notes=%d" % [ci, nm, ch.size(), off, G.snd_log.size() - lines_before])

func _flush() -> void:
	if out == "": return
	var s := rows.duplicate()
	var sm: Array = ["SUMMARY", tag]
	for k in _sum: sm.append("%s=%s" % [k, str(_sum[k])])
	s.append("\t".join(sm))
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f: f.store_string("\n".join(s) + "\n"); f.close()

func _exit_tree() -> void:
	_flush()
