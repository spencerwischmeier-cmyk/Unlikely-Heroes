extends Node
## foes495 logger (`--foes495-log=<file>`): how varied and how sensible the level 1 bots' fighting is. Run it with a real
## fight (`--no-title --no-cutscenes --enemy-test=zone --story-from=<zone> --et-bot --et-weak`). Sampled every 0.1 s:
##   PROWL   a roller waiting its turn: seconds, seconds standing (< 0.5 m in 1 s), seconds in step with another
##           waiting roller (within 6 m, headings within 25 deg)
##   RUSH    each time a roller takes its turn: secs, sideways swing off the straight line it started on (m; Vesk's own moves add to it), how far off
##           the way to him it heads (deg), bearing from
##           the last rush's (deg), how it ended (fuse, drop = turn given up, dead)
##   HSHOT   each hornet bolt: metres it travelled while aiming, metres from where it fired its last one, height over Vesk
##   HFLY    its flight since the bolt before: bearing covered (deg), turn-rounds, nearest and farthest (m), height span (m)
##   RIVET   each crew rivet: a clear line to Vesk's chest (its own barricades don't count) or what is in the way,
##           metres the shooter moved while winding up
##   CREW    seconds per crew state, and per state: seconds each member stood still, seconds the three were abreast
##           or in single file (within 0.6 m of one straight line, evenly headed)
##   BUMP    each crew roller's touch on Vesk: what it was doing, whether it cost him a cell; near_<doing> = seconds a crew
##           roller was within 2 m of him
##   SAME    seconds with 3+ aware ground bots within 15 m, and how much of it all of them moved alike (all at Vesk, all
##           away, all round him, all still; from their speeds, not from what the code calls it)
## SUM lines at the end; tools/foes495_sum.py pools logs.
static func wanted() -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--foes495-log"): return true
	return false

const DT := 0.1
var f: FileAccess
var t := 0.0
var acc := 0.0
var tr := {}              # bot id -> track
var sum := {}
var last_rush := INF
var done := false

func _ready() -> void:
	process_physics_priority = 900
	var path := "user://foes495.log"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--foes495-log="): path = a.get_slice("=", 1)
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_line("# foes495 on=%s args %s" % [preload("res://scripts/level/foes495/foes495.gd").usable(), " ".join(OS.get_cmdline_user_args())])

func _add(k: String, v := 1.0) -> void:
	sum[k] = float(sum.get(k, 0.0)) + v

func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)

## what a ground bot is doing, as a player would name it
func _tag(b: Node) -> String:
	var s = b.get("tac495") if b.get("tac495") is String else ""
	if b.get("committed") != null:
		if b.state != "chase": return String(b.state)
		if b.backoff > 0.0: return "backoff"
		return "rush" if b.committed else "prowl"
	if b.has_meta("crew495"):
		var c = instance_from_id(int(b.get_meta("crew495")))
		if c and is_instance_valid(c): return "crew_" + String(c.state) + (("_" + String(b.get_meta("job495", ""))) if String(b.get_meta("job495", "")) != "" else "")
	return "other"

func _mates(b: Node) -> int:
	var c = instance_from_id(int(b.get_meta("crew495", 0))) if b.has_meta("crew495") else null
	return c.members.size() if c and is_instance_valid(c) else 0

func _physics_process(dt: float) -> void:
	t += dt
	var pl: Node3D = Game.player
	if pl == null or not is_instance_valid(pl) or Game.input_locked: return
	var pp := pl.global_position
	var chest := pp + Vector3(0, 0.9, 0)
	for c in get_tree().get_nodes_in_group("crews"):
		for m in c.members: if is_instance_valid(m) and not m.has_meta("crew495"): m.set_meta("crew495", c.get_instance_id())
	var bots: Array = get_tree().get_nodes_in_group("bots").filter(func(b): return b is CharacterBody3D and not b.get("dead"))
	# per tick: shots and rush edges
	for b in bots:
		var id: int = b.get_instance_id()
		if not tr.has(id): tr[id] = {"h": [], "aim": false, "sh": -1.0, "com": false, "fire": 0.0, "last": Vector3.INF, "b": weakref(b)}
		var r: Dictionary = tr[id]
		if b.get("aim_line") != null:
			if b.aiming and not r.aim: r.at = b.global_position; r.path = 0.0; r.prev = b.global_position
			if b.aiming: r.path = float(r.path) + (b.global_position - (r.prev as Vector3)).length(); r.prev = b.global_position
			if r.aim and not b.aiming and b.fire_t > 2.0:
				var mv: float = r.path
				var from_last: float = (b.global_position - (r.last as Vector3)).length() if r.last != Vector3.INF else -1.0
				f.store_line("HSHOT %.1f move %.2f last %.2f h %.2f d %.1f %s" % [t, mv, from_last, b.global_position.y - pp.y, _flat(b.global_position - pp).length(), str(b.get_meta("move495", "-"))])
				_add("hshot"); if mv < 1.0: _add("hshot_still")
				if from_last >= 0.0: _add("hshot_re"); if from_last < 2.5: _add("hshot_samespot")
				r.last = b.global_position
				if r.has("fl") and int(r.fl.n) > 60:
					var q: Dictionary = r.fl
					f.store_line("HFLY %.1f secs %.1f arc %.0f turns %d near %.1f far %.1f span %.1f %s" % [t, t - float(q.t0), rad_to_deg(q.arc), int(q.turns), q.near, q.far, float(q.hi) - float(q.lo), q.mv])
				var o0 := _flat(b.global_position - pp)
				r.fl = { "t0": t, "n": 0, "arc": 0.0, "turns": 0, "run": 0.0, "a": o0.angle(), "near": INF, "far": 0.0, "hi": -INF, "lo": INF, "mv": "-" }
			if r.has("fl"):
				var q2: Dictionary = r.fl; var o1 := _flat(b.global_position - pp); var da := angle_difference(float(q2.a), o1.angle())
				q2.mv = str(b.get_meta("move498", "-")); q2.a = o1.angle(); q2.n = int(q2.n) + 1; q2.arc = float(q2.arc) + absf(da)
				if da * float(q2.run) < 0.0 and absf(float(q2.run)) > 0.2: q2.turns = int(q2.turns) + 1; q2.run = da
				elif da * float(q2.run) < 0.0: q2.run = da
				else: q2.run = float(q2.run) + da
				q2.near = minf(q2.near, o1.length()); q2.far = maxf(q2.far, o1.length())
				var hy: float = b.global_position.y - pp.y; q2.hi = maxf(q2.hi, hy); q2.lo = minf(q2.lo, hy)
			r.aim = b.aiming
		elif b.get("shoot_t") != null and b.kind() != "chief":
			if b.bump_cd > float(r.get("bcd", 0.0)) + 0.5:
				var hurt: bool = Game.combat.invuln > 0.85
				f.store_line("BUMP %.1f %s %s crew of %d" % [t, _tag(b), "hurt" if hurt else "no", _mates(b)])
				_add("bump"); _add("bump_" + _tag(b)); if hurt: _add("bump_hurt")
			r.bcd = b.bump_cd
			if _flat(b.global_position - pp).length() < 2.0: _add("near_" + _tag(b), dt)
			if b.shoot_t >= 0.0 and r.sh < 0.0: r.at = b.global_position
			if r.sh >= 0.0 and b.shoot_t < 0.0:
				var from: Vector3 = b._rivet_from()
				var ex: Array = [pl.get_rid(), b.get_rid()]
				for bb in get_tree().get_nodes_in_group("crews"):
					for q in bb.barricades: if is_instance_valid(q): ex.append(q.get_rid())
				var h := pl.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, chest, 1, ex))
				f.store_line("RIVET %.1f %s move %.2f d %.1f %s %s" % [t, "clear" if h.is_empty() else "blocked", (b.global_position - (r.at as Vector3)).length(), (b.global_position - pp).length(), _tag(b), "" if h.is_empty() else str(h.collider.name)])
				_add("rivet"); if not h.is_empty(): _add("rivet_blocked")
				if (b.global_position - (r.at as Vector3)).length() < 0.4: _add("rivet_still")
			r.sh = b.shoot_t
		elif b.get("committed") != null:
			var rushing: bool = b.committed or b.state == "fuse"
			if rushing and not r.com:
				r.id = b.get_instance_id(); r.off = 0.0; r.offt = 0.0; r.mx = 0.0; r.rt = t; r.p0 = b.global_position; r.line = _flat(pp - b.global_position).normalized(); r.side = 0.0; r.pv = pp
				var a := atan2(b.global_position.z - pp.z, b.global_position.x - pp.x)
				r.da = absf(rad_to_deg(angle_difference(last_rush, a))) if last_rush != INF else -1.0; last_rush = a
			if rushing:
				var off := _flat(b.global_position - (r.p0 as Vector3) - (pp - (r.pv as Vector3)))
				r.side = maxf(float(r.side), absf(off.cross(r.line)))
				# its shape: how far off the way to Vesk it heads, and how often it changes side (label-free)
				var dir := _flat(pp - b.global_position); var bv := _flat(b.velocity)
				if t - float(r.rt) > 0.25 and b.state != "fuse" and bv.length() > 1.0:
					var ang := rad_to_deg(dir.angle_to(bv))
					r.off = float(r.get("off", 0.0)) + absf(ang) * dt; r.offt = float(r.get("offt", 0.0)) + dt
					r.mx = maxf(float(r.get("mx", 0.0)), absf(ang))
				if b.state == "fuse": r.fz = true
			elif r.com: _rush_end(r, "fuse" if r.get("fz", false) else "drop"); r.fz = false
			r.com = rushing
	for id in tr.keys():
		var b = tr[id].b.get_ref()
		if b == null or b.get("dead"):
			if tr[id].com: _rush_end(tr[id], "fuse" if tr[id].get("fz", false) else "dead")
			tr.erase(id)
	acc += dt
	if acc < DT: return
	acc -= DT
	var tags := []
	var prowl := []
	for b in bots:
		var r: Dictionary = tr[b.get_instance_id()]
		r.h.append(b.global_position); if r.h.size() > 11: r.h.pop_front()
		if b.get("aim_line") != null or b.kind() == "chief": continue
		var aware: bool = not b.has_meta("f228") or int((b.get_meta("f228") as Dictionary).ph) == 2
		if b.has_meta("crew495"):
			var c = instance_from_id(int(b.get_meta("crew495")))
			if c and c.has_meta("f228"): aware = int((c.get_meta("f228") as Dictionary).ph) == 2
		if not aware or not b.is_on_floor() and b.t < 2.0 or b.get("state") in ["drop", "wake"]: continue
		var still: bool = r.h.size() > 10 and _flat(b.global_position - (r.h[0] as Vector3)).length() < 0.5
		var tg := _tag(b)
		_add("t_" + tg, DT); if still: _add("still_" + tg, DT)
		if _flat(b.global_position - pp).length() < 15.0:      # how it moves relative to Vesk: at him, away, round him, still
			var v := _flat(b.velocity); var ang := absf(rad_to_deg(_flat(pp - b.global_position).angle_to(v)))
			tags.append("still" if v.length() < 0.7 else ("in" if ang < 40.0 else ("out" if ang > 130.0 else "round")))
		if tg == "prowl": prowl.append(b)
	for b in prowl:
		for o in prowl:
			if o == b or _flat(o.global_position - b.global_position).length() > 6.0: continue
			var v1 := _flat(b.velocity); var v2 := _flat(o.velocity)
			if v1.length() > 0.5 and v2.length() > 0.5 and absf(v1.angle_to(v2)) < deg_to_rad(25.0): _add("prowl_instep", DT); break
	if tags.size() >= 3:
		_add("grp", DT)
		if tags.all(func(x): return x == tags[0]): _add("grp_same", DT)
		var u := {}
		for x in tags: u[x] = true
		_add("grp_kinds", DT * u.size())
	for c in get_tree().get_nodes_in_group("crews"):
		var ms: Array = c.members.filter(func(m): return is_instance_valid(m) and not m.dead)
		if c.dead or ms.is_empty() or (c.has_meta("f228") and int((c.get_meta("f228") as Dictionary).ph) != 2): continue
		_add("crew3_" + c.state, DT if ms.size() == 3 else 0.0)
		if ms.size() == 3:
			var a := _flat(ms[0].global_position); var d := _flat(ms[2].global_position); var m := _flat(ms[1].global_position)
			var best := INF
			for tri in [[a, m, d], [m, a, d], [a, d, m]]:      # the middle one's distance off the line of the other two
				var ln: Vector2 = tri[2] - tri[0]
				if ln.length() > 0.3: best = minf(best, absf((tri[1] - tri[0]).cross(ln.normalized())))
			if best < 0.6: _add("crew3_line_" + c.state, DT)

func _rush_end(r: Dictionary, how: String) -> void:
	r.com = false
	var st := "-"
	if is_instance_id_valid(int(r.id)) and instance_from_id(int(r.id)).has_meta("f495"): st = String((instance_from_id(int(r.id)).get_meta("f495") as Dictionary).get("style0", "-"))
	f.store_line("RUSH %.1f secs %.2f side %.2f da %.0f %s off %.0f max %.0f %s" % [t, t - float(r.rt), float(r.side), float(r.da), how, float(r.off) / maxf(0.01, float(r.offt)), float(r.mx), st])
	_add("rush"); _add("rush_" + how); _add("rush_side", float(r.side)); _add("rush_secs", t - float(r.rt))
	if float(r.get("offt", 0.0)) > 0.3:
		_add("rush_n"); _add("rush_off", float(r.off) / float(r.offt))
		if float(r.mx) < 25.0: _add("rush_straight")
	r.off = 0.0; r.offt = 0.0; r.mx = 0.0
	if float(r.da) >= 0.0: _add("rush_da_n"); if float(r.da) < 40.0: _add("rush_sameside")

func _exit_tree() -> void:
	if done or f == null: return
	done = true
	var ks := sum.keys(); ks.sort()
	for k in ks: f.store_line("SUM %s %.2f" % [k, sum[k]])
	f.flush()
