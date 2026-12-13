extends Node
## danger364 logger (`--danger364-log=<dir>/<tag>`, `--danger364-secs=N` quits after N s). Watches the panic crowd (crowd.gd
## people) within 45 m of Vesk at 10 Hz against the dangers round them: live bots, blasts (FX.explosion, via danger364.boom),
## and a running fight (docks105). Lives on the root (survives reloads). Writes <tag>.events.tsv and <tag>.summary.txt.
##   CALM        person-seconds strolling (a calm walk clip: sneak, carry, a freed person's run2) or idling / waving / hopping within 15 m of a live bot or of a blast
##               in the last 4 s, or inside a running fight's 24 m (not after the boss).
##   TOWARD      person-seconds running (over 3.4 m/s) toward a live bot within 14 m (heading within 60 deg of it, closing in).
##   FIRE_LINE   person-seconds standing within 1 m of the line from Vesk to a live bot within 25 m of him (between the two).
##   COWER_OPEN  person-seconds cowering with no blocked walk cell (a wall, a prop) within 1.5 m while one is within 6 m.
##               COWER_S is all cowering person-seconds (for the share).
##   SNAP        a calm clip (idle, wave, hop, sneak, slow run2, carry) changing straight to a panic clip (cower, fast run, shout).
##               SNAP_DANGER: those with danger near (the rest is the city's everyday panic: a wave, then off running).
##               ONSET counts every start of panic (for the share).
##   LOCKSTEP    a panic start within 0.15 s of two or more others within 10 m (onsets in step). SAME_WAY: of flee starts within
##               1 s and 10 m of each other, pairs heading within 15 deg (the share of pairs).
##   CALMDOWN    after a fight ends (no fight for 2 s): per freed person (liberation) within 35 m of where it ended (outside a freed
##               area the city stays in panic by design), seconds until they stop panicking
##               (out of cower / fast run / shout for 2 s). Quantiles, how many are still panicking at +20 s, and how many were
##               all calm within 0.3 s (a pop).
const D364 := preload("res://scripts/level/danger364/danger364.gd")
const D105 := preload("res://scripts/level/docks105/fight_clear.gd")
const CALM_CLIPS := ["idle", "wave", "hop", "sneak", "carry"]
const PANIC_CLIPS := ["cower", "shout"]
var out := ""
var secs_cap := 0.0
var t := 0.0
var tick := 0.0
var sum_t := 30.0
var f_ev: FileAccess
var crowd: Node
var st := {}                  # id -> per-person record
var sums := {CALM = 0.0, TOWARD = 0.0, FIRE_LINE = 0.0, COWER_OPEN = 0.0, COWER_S = 0.0, SNAP = 0, SNAP_DANGER = 0, ONSET = 0, LOCKSTEP = 0, FLEE_PAIRS = 0, SAME_WAY = 0, CALM_S_ALL = 0.0, NEAR_S = 0.0}
var calm_detail := {}
var onsets: Array = []        # [t, pos, heading or null]
var fight_was := false
var fight_off_t := -1.0
var downs: Array = []         # finished calm-down records: seconds
var down_open: Array = []     # {t0, pos, people: {id: {last_panic, done}}}
var down_pops := 0
var down_n := 0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--danger364-log="): out = a.substr(16)
		if a.begins_with("--danger364-secs="): secs_cap = a.substr(17).to_float()
	if out == "": queue_free(); return
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	f_ev = FileAccess.open(out + ".events.tsv", FileAccess.WRITE)
	f_ev.store_line("t\tkind\tid\tdetail\tvesk_d")
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ev(kind: String, id: String, detail: String, vd: float) -> void:
	f_ev.store_line("%.2f\t%s\t%s\t%s\t%.1f" % [t, kind, id, detail, vd])

func _process(dt: float) -> void:
	if f_ev == null or get_tree().paused: return
	t += dt
	if secs_cap > 0.0 and t > secs_cap: _finish(); get_tree().quit(); return
	if crowd == null or not is_instance_valid(crowd):
		var m := get_tree().root.get_node_or_null("Main")
		crowd = m.find_child("Crowd", true, false) if m else null
		if crowd and crowd.get("people") == null: crowd = null
		return
	sum_t -= dt
	if sum_t <= 0.0: sum_t = 30.0; _summary(); f_ev.flush()
	tick -= dt
	if tick > 0.0: return
	tick = 0.1
	_sample(0.1)

func _bots() -> Array:
	var r: Array = []
	for b in get_tree().get_nodes_in_group("bots"):
		if b is Node3D and b.is_inside_tree() and not b.is_in_group("dead") and b.get("dead") != true: r.append((b as Node3D).global_position)
	return r

func _sample(dt: float) -> void:
	var pl: Node3D = Game.player
	if pl == null or not is_instance_valid(pl): return
	var pp := pl.global_position
	var bots := _bots()
	var fight: bool = not (crowd.get("d105") as Dictionary).is_empty()
	var calm_all: bool = crowd.get("calm") == true
	var now := D364.now()
	var blasts: Array = []
	for b in D364.booms:
		if now - float(b[0]) < 4.0: blasts.append(b[1])
	# fight end -> calm-down watch
	if fight: fight_off_t = -1.0
	elif fight_was: fight_off_t = t
	fight_was = fight
	if fight_off_t >= 0.0 and t - fight_off_t > 2.0:
		var rec := {t0 = fight_off_t, pos = pp, people = {}}
		fight_off_t = -1.0
		down_open.append(rec)
	# target line: Vesk to the nearest live bot within 25 m
	var tgt := Vector3.INF; var td := 25.0
	for b in bots:
		var d := (b as Vector3).distance_to(pp)
		if d < td and absf(b.y - pp.y) < 6.0: td = d; tgt = b
	for p in crowd.people:
		if p.state == "gone" or not (p.node as Node3D).visible: continue
		var pos: Vector3 = p.pos
		var vd := Vector2(pos.x - pp.x, pos.z - pp.z).length()
		if vd > 45.0 or absf(pos.y - pp.y) > 10.0: continue
		var id: String = str(p.node.get_instance_id())
		var r: Dictionary = st.get(id, {})
		if r.is_empty(): r = {last = pos, anim = String(p.anim), panic = false, lp = -99.0}; st[id] = r
		var v: Vector3 = (pos - (r.last as Vector3)) / dt; v.y = 0.0
		r.last = pos
		var spd := v.length()
		if spd > 12.0: spd = 0.0; v = Vector3.ZERO           # respawn / jump, not a run
		var anim := String(p.anim)
		sums.NEAR_S += dt
		# danger round them
		var nb := Vector3.INF; var nbd := INF
		for b in bots:
			if absf(b.y - pos.y) > 6.0: continue
			var d := Vector2(b.x - pos.x, b.z - pos.z).length()
			if d < nbd: nbd = d; nb = b
		var near_blast := false
		for b in blasts:
			if (b as Vector3).distance_to(pos) < 15.0: near_blast = true
		var in_fight: bool = fight and vd < 24.0
		var threatened: bool = nbd < 15.0 or near_blast or in_fight
		var lib: bool = p.get("lib", false) == true
		var panic_now: bool = anim in PANIC_CLIPS or (p.state == "walk" and (anim == "run" or (anim == "run2" and not (lib and p.flee_from == Vector3.ZERO)))) or p.state == "cower"
		# CALM
		# (p.speed is eased by life107 at every start and stop, so the pace is read from the clip: the calm walks are the sneak,
		# the evacuees' carry and a freed person's run2 when not fleeing; anyone else in run / run2 is a panic runner)
		var calm_walk: bool = anim == "sneak" or anim == "carry" or (anim == "run2" and lib and p.flee_from == Vector3.ZERO)
		var calm_clip: bool = (p.state == "walk" and calm_walk and spd > 0.2) or (p.state in ["react", "queue"] and anim in ["idle", "wave", "hop"])
		if threatened and calm_clip and not calm_all:
			sums.CALM += dt
			var k: String = "%s/%s" % [p.state, anim]
			calm_detail[k] = float(calm_detail.get(k, 0.0)) + dt
			if not r.get("calm_logged", false): r.calm_logged = true; _ev("CALM", id, "%s bot %.1f blast %s fight %s role %s lib %s speed %.1f moved %.1f" % [k, nbd, near_blast, in_fight, p.role, lib, p.speed, spd], vd)
		elif not threatened: r.calm_logged = false
		# TOWARD
		if p.state == "walk" and spd > 3.4 and nbd < 14.0:
			var to: Vector3 = nb - pos; to.y = 0.0
			if v.normalized().dot(to.normalized()) > 0.5:
				sums.TOWARD += dt
				if not r.get("tow_logged", false): r.tow_logged = true; _ev("TOWARD", id, "bot %.1f spd %.1f" % [nbd, spd], vd)
			else: r.tow_logged = false
		# FIRE_LINE
		if tgt != Vector3.INF and fight:
			var sx := tgt.x - pp.x; var sz := tgt.z - pp.z
			var l2 := sx * sx + sz * sz
			if l2 > 1.0:
				var u := ((pos.x - pp.x) * sx + (pos.z - pp.z) * sz) / l2
				if u > 0.05 and u < 0.95:
					var qx := pp.x + sx * u - pos.x; var qz := pp.z + sz * u - pos.z
					if qx * qx + qz * qz < 1.0:
						sums.FIRE_LINE += dt
						if not r.get("fl_logged", false): r.fl_logged = true; _ev("FIRE_LINE", id, "%s/%s u %.2f" % [p.state, anim, u], vd)
					else: r.fl_logged = false
		# COWER_OPEN
		if anim == "cower":
			sums.COWER_S += dt
			var c := _cover(p)
			if c.y >= 0.0 and c.x > 1.5:
				sums.COWER_OPEN += dt
				if not r.get("co_logged", false): r.co_logged = true; _ev("COWER_OPEN", id, "cover %.1f m" % c.x, vd)
		else: r.co_logged = false
		# SNAP / ONSET / LOCKSTEP
		var was_panic: bool = r.panic
		if anim != String(r.anim):
			var pa := String(r.anim)
			var calm_prev: bool = pa in CALM_CLIPS or (pa == "run2" and not was_panic)
			var panic_new: bool = anim in PANIC_CLIPS or anim == "run"
			if calm_prev and panic_new:
				sums.SNAP += 1
				if threatened: sums.SNAP_DANGER += 1
				_ev("SNAP", id, "%s -> %s danger %s" % [pa, anim, threatened], vd)
			r.anim = anim
		if panic_now and not was_panic and t - float(r.lp) > 2.0:
			sums.ONSET += 1
			var hd = v.normalized() if spd > 1.0 else null
			var n_step := 0
			for o in onsets:
				if absf(t - float(o[0])) <= 0.15 and (o[1] as Vector3).distance_to(pos) < 10.0: n_step += 1
				if hd != null and o[2] != null and absf(t - float(o[0])) <= 1.0 and (o[1] as Vector3).distance_to(pos) < 10.0:
					sums.FLEE_PAIRS += 1
					if (hd as Vector3).dot(o[2] as Vector3) > cos(deg_to_rad(15.0)): sums.SAME_WAY += 1
			if n_step >= 2: sums.LOCKSTEP += 1; _ev("LOCKSTEP", id, "%d others" % n_step, vd)
			onsets.append([t, pos, hd])
		if panic_now: r.lp = t
		r.panic = panic_now or (was_panic and t - float(r.lp) < 2.0)
		# CALMDOWN
		for rec in down_open:
			if not lib: continue          # outside a freed area the city is still in panic (by design): only freed people calm down
			if (rec.pos as Vector3).distance_to(pos) > 35.0 and not (rec.people as Dictionary).has(id): continue
			var pr: Dictionary = rec.people.get(id, {})
			if pr.is_empty():
				pr = {first = panic_now, lastp = t if panic_now else float(rec.t0)}
				rec.people[id] = pr
			if panic_now: pr.lastp = t
	while onsets.size() > 0 and t - float(onsets[0][0]) > 1.5: onsets.pop_front()
	# close calm-down watches 40 s after the fight ended
	var keep: Array = []
	for rec in down_open:
		if t - float(rec.t0) < 40.0 and not fight: keep.append(rec); continue
		_close(rec)
	down_open = keep

func _close(rec: Dictionary) -> void:
	var n := 0; var still := 0; var ts: Array = []
	for id in rec.people:
		var pr: Dictionary = rec.people[id]
		if not pr.first and float(pr.lastp) <= float(rec.t0): continue     # never panicked after the end: not counted
		n += 1
		var dtc: float = float(pr.lastp) - float(rec.t0)
		ts.append(dtc)
		if dtc > 20.0: still += 1
	if n == 0: return
	down_n += 1
	ts.sort()
	if float(ts[ts.size() - 1]) < 0.3: down_pops += 1
	downs.append_array(ts)
	_ev("CALMDOWN", "-", "people %d  median %.1f s  max %.1f s  still at +20 s %d" % [n, ts[ts.size() / 2], ts[ts.size() - 1], still], 0.0)

## distance to the nearest blocked walk cell (x) round a person, y < 0 when none within 6 m
func _cover(p: Dictionary) -> Vector2:
	var ly: Dictionary = crowd.layers[p.layer]
	var c: Vector2i = crowd._cell(ly, p.pos)
	var best := INF
	for dz in range(-6, 7):
		for dx in range(-6, 7):
			var cc := Vector2i(c.x + dx, c.y + dz)
			if cc.x < 0 or cc.y < 0 or cc.x >= int(ly.w) or cc.y >= int(ly.h): continue     # off the island: not cover
			if crowd._walk_at(ly, cc) != 0: continue
			var d := Vector2(dx, dz).length()
			if d < best: best = d
	if best > 6.0: return Vector2(0, -1)
	return Vector2(maxf(best - 0.5, 0.0), 1)

func _finish() -> void:
	for rec in down_open: _close(rec)
	down_open = []
	_summary()

## the summary so far (rewritten every 30 s, so a run cut short still leaves one)
func _summary() -> void:
	var dw: Array = downs.duplicate()
	var f := FileAccess.open(out + ".summary.txt", FileAccess.WRITE)
	f.store_line("secs\t%.0f" % t)
	f.store_line("near_person_s\t%.0f" % sums.NEAR_S)
	for k in ["CALM", "TOWARD", "FIRE_LINE", "COWER_OPEN", "COWER_S"]: f.store_line("%s_s\t%.1f" % [k, sums[k]])
	for k in ["SNAP", "SNAP_DANGER", "ONSET", "LOCKSTEP", "FLEE_PAIRS", "SAME_WAY"]: f.store_line("%s\t%d" % [k, sums[k]])
	dw.sort()
	f.store_line("CALMDOWN_fights\t%d" % down_n)
	f.store_line("CALMDOWN_people\t%d" % dw.size())
	if dw.size() > 0:
		f.store_line("CALMDOWN_median_s\t%.1f" % dw[dw.size() / 2])
		f.store_line("CALMDOWN_p90_s\t%.1f" % dw[int(dw.size() * 0.9)])
		f.store_line("CALMDOWN_over20\t%d" % dw.filter(func(x): return x > 20.0).size())
	f.store_line("CALMDOWN_pops\t%d" % down_pops)
	var ks := calm_detail.keys(); ks.sort()
	for k in ks: f.store_line("calm_by\t%s\t%.1f" % [k, calm_detail[k]])
	f.close()
	f_ev.flush()
