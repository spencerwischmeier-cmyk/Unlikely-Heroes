extends Node
## rail496 probe (`--rail496-probe[=out.tsv]`, headless, with --no-title --no-cutscenes --no-bots --no-capture --fixed-fps 60
## --save=<scratch>): how the 14 rails connect (grind315_probe.gd: do catches and exits work; grind495_probe.gd: how a ride
## looks). `--rail496-parts=map,near,exit,hop,feet`, `--rail496-only=<rails>`, `--rail496-trace`.
##   map   each rail's ends, the floor nearest to them, and the other rails near its ends or beside it
##   near  from floor spots 3 and 5 m round each end he runs at the rail as a player would (a jump when it is overhead): caught?
##   exit  rides off both ends and jumps off at every fifth, stick at rest / held on / steered
##         back over the rail: where he comes down and what is there
##   hop   rails with a line beside them: steer and jump at every metre, stick held 0.25 s / 0.4 s / until he is down
##   feet  the boots' height over the bar tick by tick after a catch

var out := "user://rail496.tsv"
var only: Array = []
var parts: Array = ["map", "near", "exit", "hop", "feet"]
var trace := OS.get_cmdline_user_args().has("--rail496-trace")
var P: CharacterBody3D
var L: Node
var rows: PackedStringArray = []
var fell := false
var holds: Array = [0.4] if OS.get_cmdline_user_args().has("--rail496-hold1") else [0.25, 0.4, 9.0]
var ends_only := OS.get_cmdline_user_args().has("--rail496-ends")
var sticks: Array = ["rest", "on", "steer"]
var prof := {}      # "rail:dir" -> speed at every metre of a ride from that end

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = 100
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--rail496-probe="): out = a.substr(16)
		elif a.begins_with("--rail496-only="): only = Array(a.substr(15).split(","))
		elif a.begins_with("--rail496-sticks="): sticks = Array(a.substr(17).split(","))
		elif a.begins_with("--rail496-parts="): parts = Array(a.substr(16).split(","))
	_run.call_deferred()

func _row(s: String) -> void:
	rows.append(s); print("[rail496] ", s)

func _frames(n: int) -> void:
	for i in n: await get_tree().physics_frame

func _q(r: Dictionary, u: float) -> Vector3:
	return r.path.to_global(r.curve.sample_baked(clampf(u, 0.0, r.length)))

func _t(r: Dictionary, u: float) -> Vector3:
	return (_q(r, u + 0.3) - _q(r, u - 0.3)).normalized()

func _flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0, v.z).normalized()

func _near_u(r: Dictionary, w: Vector3) -> float:
	return r.curve.get_closest_offset(r.path.to_local(w))

func _ray(a: Vector3, b: Vector3) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b); q.collision_mask = 1; q.exclude = [P.get_rid()]
	return P.get_world_3d().direct_space_state.intersect_ray(q)

func _floor(from: Vector3, depth: float) -> Vector3:
	var h := _ray(from, from - Vector3(0, depth, 0))
	return h.position if not h.is_empty() and (h.normal as Vector3).y > 0.7 else Vector3.INF

func _v(v: Vector3) -> String:
	return "(%.1f %.1f %.1f)" % [v.x, v.y, v.z]

func _rel() -> void:
	for a in ["move_forward", "jump", "move_left", "move_right", "move_back", "dash"]: Input.action_release(a)

func _stick(d: Vector3) -> void:
	for a in ["move_forward", "move_left", "move_right", "move_back"]: Input.action_release(a)
	if d.length() < 0.05: return
	var yaw: float = P.cam.yaw
	var vy := d.dot(Vector3(sin(yaw), 0, cos(yaw))); var vx := d.dot(Vector3(-cos(yaw), 0, sin(yaw)))
	if absf(vy) > 0.02: Input.action_press("move_forward" if vy > 0.0 else "move_back", clampf(absf(vy), 0, 1))
	if absf(vx) > 0.02: Input.action_press("move_right" if vx > 0.0 else "move_left", clampf(absf(vx), 0, 1))

func _reset(pos: Vector3, vel: Vector3, face: Vector3) -> void:
	_rel()
	P.riding = false; P.swing_hook = null; P.rail_cool = 0.0; P.last_rail = null; P.last_rail_t = 0.0
	P.dash_t = 0.0; P.dash_cd = 0.0; P.sliding = false; P.carry_t = 0.0; P.jump_buf = 0.0; P.dash_buf = 0.0
	P.vault_dur = 0.0; P.h81 = {}; P.long_jump = false; P.vis_off = Vector3.ZERO
	P.global_position = pos; P.velocity = vel; P.grounded = false; P.jumps = 1
	P.cam.yaw = atan2(face.x, face.z); P.face_yaw = P.cam.yaw; P.cam.look_idle = 9.0
	if P.cam.has_method("snap"): P.cam.snap(P)
	fell = false

func _home() -> void:
	_rel(); P.riding = false; P.velocity = Vector3.ZERO
	P.global_position = L.start_pos if L.get("start_pos") != null else Vector3(0, 1, 0)
	await _frames(12)

func _run() -> void:
	while Game.player == null or Game.level == null or Game.main == null: await get_tree().physics_frame
	await _frames(240)
	L = Game.level; P = Game.player
	Game.complete("dodger_launch"); Game.complete("junkyard")
	Game.player_fell.connect(func(): fell = true)
	Game.input_locked = false
	var locked: Array = L.rails.map(func(r): return r.locked)
	for i in L.rails.size(): L.set_rail_locked(i, false)
	for g in L.gates.keys(): L.open_gate(g)
	await _frames(30)
	for i in L.rails.size():
		if not only.is_empty() and not only.has(str(i)): continue
		if parts.has("map"): _map(i, locked[i])
		if parts.has("near"): await _near(i)
		if parts.has("exit") or parts.has("hop"): for d in [1.0, -1.0]: await _profile(i, d)
		if parts.has("exit"): await _exits(i)
		if parts.has("hop"): await _hops(i)
		if parts.has("feet"): await _feet_case(i)
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f: f.store_string("\n".join(rows) + "\n")
	print("[rail496] done")
	get_tree().quit()

# ------------------------------------------------------------------ map
func _map(i: int, locked: bool) -> void:
	var r: Dictionary = L.rails[i]
	_row("map\t%d\t%s -> %s\tlen %.0f%s" % [i, _v(_q(r, 0.0)), _v(_q(r, r.length)), r.length, "\tlocked at first" if locked else ""])
	for e in [0.0, r.length]:
		var w := _q(r, e)
		var best := Vector3.INF
		for k in range(1, 13):
			for a in 16:
				var d := Vector3(cos(TAU * a / 16), 0, sin(TAU * a / 16)) * k * 0.5
				var f := _floor(w + d + Vector3(0, 1.8, 0), 6.0)
				if f != Vector3.INF and f.distance_to(w) < best.distance_to(w): best = f
		_row("map\t%d\t%s\tnearest floor %s" % [i, "start" if e == 0.0 else "end", "none within 6 m" if best == Vector3.INF else "%s: %.1f m across, %.1f below" % [_v(best), Vector2(best.x - w.x, best.z - w.z).length(), w.y - best.y]])
		for j in L.rails.size():
			if j == i: continue
			var o: Dictionary = L.rails[j]
			var c := _q(o, _near_u(o, w))
			if c.distance_to(w) < 25.0: _row("map\t%d\t%s\trail %d passes %.1f m off (%.1f across, %.1f up) at %.0f of %.0f m, seen %s" % [i, "start" if e == 0.0 else "end", j, c.distance_to(w), Vector2(c.x - w.x, c.z - w.z).length(), c.y - w.y, _near_u(o, w), o.length, _ray(w + Vector3(0, 1.5, 0), c + Vector3(0, 0.4, 0)).is_empty()])

# ------------------------------------------------------------------ getting on
func _near(i: int) -> void:
	var r: Dictionary = L.rails[i]
	for e in [0.0, r.length]:
		var w := _q(r, e)
		var din := 1.0 if e == 0.0 else -1.0
		var got := 0; var n := 0; var bad := ""
		for rad in [3.0, 5.0]:
			for a in 12:
				var ang := TAU * a / 12
				var s := _floor(w + Vector3(cos(ang), 0, sin(ang)) * rad + Vector3(0, 2.0, 0), 5.0)
				if s == Vector3.INF: continue
				if not _ray(s + Vector3(0, 0.9, 0), Vector3(w.x, maxf(w.y + 0.5, s.y + 0.9), w.z)).is_empty(): continue
				n += 1
				var res: String = await _approach(r, e, din, s)
				if res == "": got += 1
				else: bad += " %d/%.0fm:%s" % [int(rad_to_deg(ang)), rad, res]
		_row("near\t%d\t%s\t%d of %d%s" % [i, "start" if e == 0.0 else "end", got, n, "\t" + bad if bad != "" else ""])

## runs at the rail's end and on along it; "" = caught
func _approach(r: Dictionary, e: float, din: float, s: Vector3) -> String:
	var w := _q(r, e)
	_reset(s + Vector3(0, 0.05, 0), Vector3.ZERO, _flat(w - s))
	P.grounded = true; P.jumps = 0
	var t := 0.0; var jumped := false; var near := INF; var dy := 0.0; var held := 0
	var still := 0.0
	while t < 3.0:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		still = still + get_physics_process_delta_time() if P.grounded and t > 0.3 and Vector2(P.velocity.x, P.velocity.z).length() < 1.5 else 0.0
		if P.riding:
			if P.rail == r: return ""
			return "other rail %d" % L.rails.find(P.rail)
		if fell: return "fell (%.1f m off, %.1f up)" % [near, dy]
		var p := P.global_position
		var c := _q(r, _near_u(r, p))
		var d := Vector2(c.x - p.x, c.z - p.z).length()
		if d < near: near = d; dy = p.y - c.y
		var to := w + _flat(_t(r, e) * din) * (0.8 if Vector2(w.x - p.x, w.z - p.z).length() > 1.2 else 4.0) - p; to.y = 0.0
		P.cam.yaw = atan2(to.x, to.z)
		_stick(to.normalized())
		if held > 0:
			held -= 1
			if held == 0: Input.action_release("jump")
		elif not jumped and P.grounded and still > 0.15: jumped = true; held = 14; Input.action_press("jump")      # up against something: over it
		elif not jumped and P.grounded and c.y - p.y > 0.5 and Vector2(w.x - p.x, w.z - p.z).length() < 2.4: jumped = true; held = 14; Input.action_press("jump")
		if trace: print("[rail496]   t %.2f p %s v %s d %.2f dy %.2f g %s" % [t, _v(p), _v(P.velocity), d, p.y - c.y, P.grounded])
	var who := ""
	for k in P.get_slide_collision_count():
		var sc := P.get_slide_collision(k); var cc: Node = sc.get_collider()
		if sc.get_normal().y < 0.5: who = " against %s" % (str(L.get_path_to(cc)).right(40) if cc and L.is_ancestor_of(cc) else str(cc))
	return "missed (%.1f m off, %.1f up, at %s%s)" % [near, dy, _v(P.global_position), who]

# ------------------------------------------------------------------ exits
func _on(r: Dictionary, u: float, d: float, spd: float) -> bool:
	var t0 := _flat(_t(r, u)) * d
	_reset(_q(r, u) + Vector3(0, 0.2, 0), _t(r, u) * d * 8.0, t0)
	for k in 4:
		await get_tree().physics_frame
		if P.riding: break
	if not P.riding or P.rail != r: return false
	P.rail_dir = d; P.rail_speed = spd; P.vis_off = Vector3.ZERO
	return true

func _profile(i: int, d: float) -> void:
	var r: Dictionary = L.rails[i]
	var pr: Array = []; pr.resize(int(r.length) + 2); pr.fill(12.0)
	if await _on(r, 0.6 if d > 0.0 else r.length - 0.6, d, 12.0):
		var t := 0.0
		while P.riding and t < 12.0:
			await get_tree().physics_frame
			t += get_physics_process_delta_time()
			if P.riding: pr[int(P.rail_off)] = P.rail_speed
	prof["%d:%d" % [i, int(d)]] = pr
	await _home()

func _exits(i: int) -> void:
	var r: Dictionary = L.rails[i]
	for d in [1.0, -1.0]:
		for st in sticks:
			for k in ([1.0] if ends_only else [0.2, 0.4, 0.6, 0.8, 1.0]):
				var u: float = r.length * (k if d > 0.0 else 1.0 - k)
				var u0 := clampf(u - d * 3.0, 0.5, r.length - 0.5)
				if not await _on(r, u0, d, prof["%d:%d" % [i, int(d)]][int(u0)]): _row("exit\t%d\t%s\t%s\t%.0f%%\tnot on" % [i, "fwd" if d > 0 else "back", st, k * 100]); continue
				_row("exit\t%d\t%s\t%s\t%s\t%s" % [i, "fwd" if d > 0 else "back", st, "end" if k == 1.0 else "jump %.0f%%" % (k * 100), await _leave(r, u, d, st, k < 1.0)])
				await _home()

func _leave(r: Dictionary, u: float, d: float, st: String, jump: bool) -> String:
	var t := 0.0; var air := 0.0; var left := Vector3.INF; var fl := 0; var hit := ""; var again := ""
	var held := 0; var land := Vector3.INF; var after := 0.0; var v0 := Vector3.ZERO
	while t < 9.0:
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time()
		t += dt
		if held > 0:
			held -= 1
			if held == 0: Input.action_release("jump")
		if P.riding and left == Vector3.INF:
			if st == "on": _stick(_flat(P.velocity))
			if jump and held == 0 and P.rail_off * d >= u * d: held = 12; Input.action_press("jump")
			continue
		if left == Vector3.INF: left = P.global_position; v0 = P.velocity
		if fell: return "FELL from %s at %.0f m/s%s" % [_v(left), Vector2(v0.x, v0.z).length(), hit]
		if P.riding: return "caught rail %d after %.1f s" % [L.rails.find(P.rail), air]
		if st == "on" and land == Vector3.INF: _stick(_flat(v0))
		if st == "steer" and land == Vector3.INF:      # back over the rail, as a player who wants to stay on it
			var to := _q(r, _near_u(r, P.global_position) + d * 3.0) - P.global_position; to.y = 0.0
			_stick(_flat(to))
		for k in P.get_slide_collision_count():
			var sc := P.get_slide_collision(k)
			if sc.get_normal().y < 0.5 and hit == "" and land == Vector3.INF:
				var c: Node = sc.get_collider()
				hit = ", hits %s at %s after %.1f s" % [str(L.get_path_to(c)).right(46) if c and L.is_ancestor_of(c) else str(c), _v(sc.get_position()), air]
		if land == Vector3.INF:
			air += dt
			fl = fl + 1 if P.is_on_floor() else 0
			if fl >= 3: land = P.global_position; _rel()
		else:
			after += dt
			if after > 1.0: break
	if land == Vector3.INF: return "still in the air %s%s" % [_v(P.global_position), hit]
	var f := _flat(v0)
	var room := 0.0
	while room < 6.0 and _floor(land + f * (room + 0.5) + Vector3(0, 0.6, 0), 1.8) != Vector3.INF and _ray(land + Vector3(0, 0.9, 0), land + f * (room + 0.5) + Vector3(0, 0.9, 0)).is_empty(): room += 0.5
	var fw := _ray(P.global_position + Vector3(0, 0.9, 0), P.global_position + f * 8.0 + Vector3(0, 0.9, 0))
	hit = ", left at %.1f m/s, stands %s from a wall%s" % [Vector2(v0.x, v0.z).length(), "%.1f m" % (fw.position as Vector3).distance_to(P.global_position + Vector3(0, 0.9, 0)) if not fw.is_empty() else "over 8 m", hit]
	return "lands %s, %.1f below, %.1f m on, %.1f s, room ahead %.1f m%s" % [_v(land), left.y - land.y, Vector2(land.x - left.x, land.z - left.z).length(), air, room, hit]

# ------------------------------------------------------------------ hops
func _hops(i: int) -> void:
	var r: Dictionary = L.rails[i]
	for j in L.rails.size():
		if j == i: continue
		var o: Dictionary = L.rails[j]
		var us: Array = []
		var u := 1.0
		while u < r.length - 0.5:
			var p := _q(r, u); var c := _q(o, _near_u(o, p))
			var ou := _near_u(o, p)
			if ou > 0.05 and ou < o.length - 0.05 and Vector2(c.x - p.x, c.z - p.z).length() < 9.0 and absf(c.y - p.y) < 3.0: us.append(u)
			u += 1.0
		if us.size() < 3: continue
		for d in [1.0, -1.0]:
			for hold in holds:
				var ok := 0; var s := ""
				for uu in us:
					var res: Array = await _hop(r, o, uu, d, hold)
					if res[0] == "+": ok += 1
					var p := _q(r, uu); var c := _q(o, _near_u(o, p))
					s += " %s%.0f(%.1f,%.1f%s%s)" % [res[0], uu, Vector2(c.x - p.x, c.z - p.z).length(), c.y - p.y, "" if res[1] else " unseen", "" if res[0] == "+" else " by %.1f/%.1f%s" % [res[2], res[3], "/fell" if res[4] else ""]]
				_row("hop\t%d->%d\t%s\thold %s\t%d of %d\t%s" % [i, j, "fwd" if d > 0 else "back", str(hold) if hold < 5 else "on", ok, us.size(), s])

## [mark, target in view, how close he came across, how high over it then, fell]
func _hop(r: Dictionary, o: Dictionary, u: float, d: float, hold: float) -> Array:
	var u0 := clampf(u - d * 4.0, 0.3, r.length - 0.3)
	if not await _on(r, u0, d, prof["%d:%d" % [L.rails.find(r), int(d)]][int(u0)]): return ["?", false, 0.0, 0.0, false]
	var t := 0.0; var jt := -1.0; var seen := false; var near := INF; var dy := 0.0; var sd := Vector3.ZERO
	while t < 4.0:
		await get_tree().physics_frame
		var dt := get_physics_process_delta_time(); t += dt
		if jt < 0.0:
			if not P.riding: return ["?", false, 0.0, 0.0, fell]
			if P.rail_off * d >= u * d:
				jt = 0.0
				var tt := _flat(_t(r, P.rail_off)) * d
				var c := _q(o, _near_u(o, P.global_position + tt * 4.0))
				for g in [2.0, 5.0, 8.0, 12.0, 16.0]: seen = seen or _seen(_q(o, _near_u(o, _q(r, P.rail_off + d * g))))
				var to := c - P.global_position; to.y = 0.0
				sd = (to - tt * to.dot(tt)).normalized()
				_stick(sd); Input.action_press("jump")
			continue
		jt += dt
		if jt > 0.1: Input.action_release("jump")
		if jt > hold: _stick(Vector3.ZERO)
		else: _stick(sd)
		if P.riding and P.rail == o: _rel(); return ["+", seen, 0.0, 0.0, false]
		if P.riding: continue
		var c2 := _q(o, _near_u(o, P.global_position))
		var dd := Vector2(c2.x - P.global_position.x, c2.z - P.global_position.z).length()
		if dd < near: near = dd; dy = P.global_position.y - c2.y
		if trace: print("[rail496]   hop u %.0f t %.2f p %s v %s off %.2f/%.2f floor %s" % [u, jt, _v(P.global_position), _v(P.velocity), dd, P.global_position.y - c2.y, P.is_on_floor()])
		if fell or (jt > 0.25 and P.is_on_floor()): break
	_rel()
	return ["-", seen, near, dy, fell]

## the point is inside a 16:9 picture (the headless window is square) and nothing solid is before it
func _seen(w: Vector3) -> bool:
	var c: Camera3D = P.cam.camera
	var l: Vector3 = c.global_transform.affine_inverse() * w
	if l.z > -0.1: return false
	var ty := tan(deg_to_rad(c.fov * 0.5))
	return absf(l.y / l.z) < ty * 0.96 and absf(l.x / l.z) < ty * 16.0 / 9.0 * 0.96 and _ray(c.global_position, w + Vector3(0, 0.4, 0)).is_empty()

# ------------------------------------------------------------------ the boots after a catch
func _feet_case(i: int) -> void:
	var r: Dictionary = L.rails[i]
	var t0 := _flat(_t(r, 0.5))
	for c in ["run", "drop"]:
		var f := _floor(_q(r, 0.0) - t0 * 3.5 + Vector3(0, 1.5, 0), 3.5)
		if c == "run" and f == Vector3.INF: continue
		var v0 := t0 * 8.0
		if c == "run": _reset(f + Vector3(0, 0.05, 0), Vector3.ZERO, t0); Input.action_press("move_forward")
		else: _reset(_q(r, 6.0) + Vector3(0, 1.6, 0) - t0 * 3.6, v0 + Vector3(0, 2.0, 0), _flat(_t(r, 6.0)))
		var ids: Array = []
		for b in ["foot.L", "foot.R"]: ids.append(P.skel.find_bone(b))
		var s := ""; var n := 0; var t := 0.0; var pop := 0.0; var was: Array = []; var sum := 0.0
		while n < 48 and t < 3.0:
			await get_tree().physics_frame
			var dt := get_physics_process_delta_time(); t += dt
			if P.riding: n += 1; _rel()
			elif n > 0: break
			var tan := _t(r, P.rail_off); var nrm := tan.cross(Vector3.UP).normalized().cross(tan).normalized()
			var g: Array = []; var at: Array = []
			for k in ids:
				var w: Vector3 = P.skel.global_transform * P.skel.get_bone_global_pose(k).origin
				at.append(w); g.append((w - _q(r, _near_u(r, w))).dot(nrm) - 0.13)
			if n > 0 and n < 40 and not was.is_empty():
				for k in 2: pop = maxf(pop, (was[k] as Vector3 + P.velocity * dt).distance_to(at[k]))
			was = at
			if n > 0 and n <= 36: sum += (absf(g[0]) + absf(g[1])) * 0.5 / 36.0
			var e: Array = P.m495.feet.map(func(q): return q.err.length()) if P.m495.ok else [0.0, 0.0]
			if n in [1, 4, 8, 12, 18, 24, 36, 48]: s += "\t%d: %.2f %.2f (carry %.2f %.2f, body %.2f)" % [n, g[0], g[1], e[0], e[1], P.vis_off.length()]
		_row("feet\t%d\t%s\tmean gap in 0.3 s %.3f\tworst step %.1f cm%s" % [i, c, sum, pop * 100.0, s])
		await _home()
