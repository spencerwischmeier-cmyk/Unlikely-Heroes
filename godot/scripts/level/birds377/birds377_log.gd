extends Node
## birds377 logger (`--birds377-log=<dir>/<tag>`, `--birds377-secs=N` quits after N s). On the root. Reads every level 1 bird
## (birds377_src.gd) each frame, from the scene itself (node positions, visibility, wing angles), whatever birds377 is set to:
##   POP_OUT / POP_IN  a bird hidden / shown in plain view (in the camera frustum, within 45 m)
##   VANISH            a flying bird hidden within 60 m of Vesk (anywhere); JUMP: a shown bird moved over 2.5 m in one frame
##   THROUGH           a flying bird's frame step crosses a collider (rays, all layers but the guards; not within 1 m of a perch)
##   IN_MAP            frames a flying bird spends in a fly339 cell taken by visible scenery (not within 1.5 m of a perch)
##   FLOAT / SINK      a resting bird over 8 cm above / 5 cm into the collider under it (ray down; one per rest)
##   FLUSH             a resting bird takes off. TOWARD: its first 0.4 s heads toward Vesk (within 10 m). DIST: Vesk's distance
##   MISS              Vesk within 2 m of a resting bird for 0.5 s and it stays; BOOM_MISS / SHOT_MISS: a blast within 12 m
##                     (D364.booms) / a shot fired within 15 m and it is still sitting 1.5 s later
##   SETTLE            seconds from a flush to its next rest; HOME: back on its first spot (count, seconds away)
##   FLAP_REST         s a resting bird's wings beat; CLIMB_STILL: s climbing over 1 m/s with still wings
##   FLAP_SHARE        flying time with beating wings (per kind); LOCKSTEP: circling pairs (<25 m apart, both shown) whose
##                     distance moved under 0.5 m over a 10 s window, of all such pair-windows
##   NEAR_S            seconds with a shown bird within 25 m of Vesk, per area Vesk is in (AREA_S: seconds in that area)
const SRC := preload("res://scripts/level/birds377/birds377_src.gd")
const D364 := preload("res://scripts/level/danger364/danger364.gd")
const SOLID := 0xFFFFFFFF & ~((1 << 9) | (1 << 10) | (1 << 23))
var out := ""
var secs_cap := 0.0
var t := 0.0
var sum_t := 30.0
var f_ev: FileAccess
var L: Node
var lib: Node
var views: Array = []
var scan_t := 3.0
var st := {}        # node id -> per-bird state
var k := { POP_OUT = 0, POP_IN = 0, VANISH = 0, JUMP = 0, THROUGH = 0, IN_MAP = 0, FLOAT = 0, SINK = 0, FLUSH = 0, TOWARD = 0,
	MISS = 0, BOOM_MISS = 0, SHOT_MISS = 0, SETTLES = 0, HOME = 0, FLAP_REST = 0.0, CLIMB_STILL = 0.0, RESTS = 0,
	LOCK_PAIRS = 0, LOCK_RIGID = 0 }
var settle: Array = []
var home_s: Array = []
var flush_d: Array = []
var fly_s := { perch = 0.0, circle = 0.0 }
var flap_s := { perch = 0.0, circle = 0.0 }
var near_s := {}
var area_s := {}
var by_sys := {}
var kind_n := {}    # THROUGH / IN_MAP per kind (perch / circle)
var lock := {}      # pair key -> [min, max, t0]
var lock_t := 0.0
var shots := 0
var shot_ev: Array = []     # [t, pos]
var boom_seen := {}
var area_t := 0.0
var cur_area := ""
var census_done := false
var last_pp := Vector3.ZERO
var tele_t := -10.0
var _q := PhysicsRayQueryParameters3D.new()

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--birds377-log="): out = a.substr(15)
		if a.begins_with("--birds377-secs="): secs_cap = a.substr(16).to_float()
	if out == "": queue_free(); return
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	f_ev = FileAccess.open(out + ".events.tsv", FileAccess.WRITE)
	f_ev.store_line("t\tevent\tsys\tdetail\tx\ty\tz")
	process_priority = 30000
	_q.collision_mask = SOLID

func _ev(e: String, sys: String, detail: String, p: Vector3) -> void:
	f_ev.store_line("%.2f\t%s\t%s\t%s\t%.1f\t%.1f\t%.1f" % [t, e, sys, detail, p.x, p.y, p.z])

func _area(p: Vector3) -> String:
	if lib == null or not is_instance_valid(lib): lib = Game.main.get_node_or_null("Liberation") if Game.main else null
	if lib == null or lib.get("L") == null: return ""
	return lib.area_at(p)

func _process(dt: float) -> void:
	if f_ev == null or get_tree().paused: return
	var pl: Node3D = Game.player
	if pl == null or not is_instance_valid(pl) or not pl.is_inside_tree(): return
	dt = minf(dt, 0.1)
	t += dt
	if secs_cap > 0.0 and t > secs_cap: _summary(); f_ev.flush(); get_tree().quit(); return
	sum_t -= dt
	if sum_t <= 0.0: sum_t = 30.0; _summary(); f_ev.flush()
	if L == null or not is_instance_valid(L): L = Game.level if "level" in Game and Game.level else (Game.main.get_node_or_null("Level") if Game.main else null)
	if L == null: L = pl.get_parent()
	scan_t -= dt
	if scan_t <= 0.0:
		scan_t = 5.0
		views = SRC.collect(L)
		if not census_done and t > 40.0:
			census_done = true; _census()
			for e in rest_wait: _rest_check(e[0], e[1], null, null)
			rest_wait.clear()
	var pp := pl.global_position
	if pp.distance_to(last_pp) > 4.0: tele_t = t      # a teleport (the driver): culling by Vesk's spot runs a frame before the camera
	last_pp = pp
	var cam := get_viewport().get_camera_3d()
	var space := pl.get_world_3d().direct_space_state
	var fl = load("res://scripts/level/fly339/fly339.gd").me
	# fresh shots and blasts
	var cb = pl.get("combat")
	if cb != null:
		var sf: int = cb.get("shots_fired") if cb.get("shots_fired") != null else 0
		if sf > shots: shot_ev.append([t, pp])
		shots = sf
	for bm in D364.booms:
		var key := "%.3f" % float(bm[0])
		if not boom_seen.has(key): boom_seen[key] = t; shot_ev.append([t, bm[1] as Vector3, "boom"])
	while shot_ev.size() > 0 and t - float(shot_ev[0][0]) > 3.0: shot_ev.pop_front()
	area_t -= dt
	if area_t <= 0.0: area_t = 1.0; cur_area = _area(pp)
	area_s[cur_area] = float(area_s.get(cur_area, 0.0)) + dt
	var any_near := false
	for v in views:
		var n: Node3D = v.n
		if not is_instance_valid(n) or not n.is_inside_tree(): continue
		var id := n.get_instance_id()
		var p := n.global_position
		var shown := n.is_visible_in_tree()
		if not st.has(id):
			st[id] = { p = p, shown = shown, rest = 0.0, resting = false, spot = p, home = p, fly = 0.0, w = _wing(v), still = 0.0,
				near = 0.0, missed = false, pend = [], chk = {}, flush_t = -1.0, flush_p = p, away = false, beat = 0.0, beat_rest = 0.0 }
			continue
		var s: Dictionary = st[id]
		var pv: Vector3 = s.p
		var mv := p - pv
		var sp := mv.length() / maxf(dt, 0.001)
		var hd := Vector2(p.x - pp.x, p.z - pp.z).length()
		var in_view := cam != null and p.distance_to(cam.global_position) < 45.0 and cam.is_position_in_frustum(p)
		var in_view_old := cam != null and pv.distance_to(cam.global_position) < 45.0 and cam.is_position_in_frustum(pv)
		if shown != s.shown and t - tele_t > 0.6:
			if not shown and in_view_old: k.POP_OUT += 1; _ev("POP_OUT", v.sys, "%.0fm" % pv.distance_to(cam.global_position), pv)
			if shown and in_view: k.POP_IN += 1; _ev("POP_IN", v.sys, "%.0fm" % p.distance_to(cam.global_position), p)
			if not shown and not s.resting and pv.distance_to(pp) < 60.0 and v.kind == "perch": k.VANISH += 1; _ev("VANISH", v.sys, "", pv)
		if shown and s.shown and mv.length() > 2.5 and dt < 0.06: k.JUMP += 1; _ev("JUMP", v.sys, "%.1fm" % mv.length(), p)
		# wings
		var w := _wing(v)
		var beating := absf(w - float(s.w)) > 0.012
		s.w = w
		if shown and hd < 25.0 and absf(p.y - pp.y) < 15.0: any_near = true
		if shown:
			var off_spot: bool = p.distance_to(s.spot) > 0.35 or not s.resting
			var flying: bool = sp > 0.6 and off_spot
			if flying:
				fly_s[v.kind] += dt
				if beating: flap_s[v.kind] += dt
				if mv.y / maxf(dt, 0.001) > 1.0 and not beating:
					s.still += dt
					if s.still > 0.3: k.CLIMB_STILL += dt
				else: s.still = 0.0
				var dpe := minf(p.distance_to(s.spot), p.distance_to(s.home))
				if dpe > 1.0 and mv.length() > 0.01 and dt < 0.06:
					_q.from = pv; _q.to = p; _q.exclude = [pl.get_rid()]
					var hit := space.intersect_ray(_q)
					if not hit.is_empty() and (hit.position as Vector3).distance_to(s.home) > 1.0:
						# held until it rests: a hit within 1.2 m of where it lands is the landing itself
						s.pend.append(["THROUGH", hit.position, str(hit.collider.name if hit.collider else "?") + " " + str(hit.collider.get_parent().name if hit.collider and hit.collider.get_parent() else "")])
				if dpe > 1.5 and fl != null and is_instance_valid(fl) and fl.built and fl.has(fl._key(p)):
					s.pend.append(["IN_MAP", p, ""])
			if not flying and sp < 0.08:
				s.rest += dt
				if s.rest > 1.0 and not s.resting:
					s.resting = true; s.spot = p; k.RESTS += 1
					_commit(v, s, p)
					if s.flush_t >= 0.0:
						settle.append(t - float(s.flush_t)); k.SETTLES += 1; s.flush_t = -1.0
						if p.distance_to(s.home) < 0.5 and s.away: k.HOME += 1; home_s.append(t - float(s.left_t)); s.away = false
					_rest_check(v, p, space, pl)
			elif flying or (s.rest > 0.0 and sp >= 0.08 and off_spot):
				s.rest = 0.0
				if s.resting and flying and v.kind == "perch":
					s.resting = false; k.FLUSH += 1; s.flush_t = t; s.flush_p = pv; s.tw = true
					if not s.away: s.away = true; s.left_t = t
					flush_d.append(hd); _ev("FLUSH", v.sys, "%.1fm" % hd, pv)
				elif s.resting: s.resting = false
			if s.get("tw", false) and t - float(s.flush_t) > 0.4 and s.flush_t >= 0.0:
				s.tw = false
				var fp: Vector3 = s.flush_p
				var vd := Vector2(fp.x - pp.x, fp.z - pp.z)
				if vd.length() < 10.0:
					var go := Vector2(p.x - fp.x, p.z - fp.z)
					if go.length() > 0.2 and go.normalized().dot(vd.normalized()) < -0.2: k.TOWARD += 1; _ev("TOWARD", v.sys, "", fp)
			if s.resting:
				if beating: s.beat_rest += dt
				else: s.beat_rest = maxf(0.0, s.beat_rest - dt)
				if s.beat_rest > 0.5: k.FLAP_REST += dt
				# misses: Vesk right beside it, a blast or a shot near it, and it sits on
				if hd < 2.0 and absf(p.y - pp.y) < 2.5:
					s.near += dt
					if s.near > 0.5 and not s.missed: s.missed = true; k.MISS += 1; _ev("MISS", v.sys, "", p)
				else: s.near = 0.0; s.missed = false
				for e in shot_ev:
					var et: float = e[0]
					if t - et < 1.5: continue
					var ek := "%d_%.2f" % [id, et]
					if s.chk.has(ek): continue
					s.chk[ek] = true
					if s.rest - (t - et) < 0.0: continue    # it sat down after the event
					if (e[1] as Vector3).distance_to(p) < (12.0 if e.size() > 2 else 15.0):
						if e.size() > 2: k.BOOM_MISS += 1; _ev("BOOM_MISS", v.sys, "", p)
						else: k.SHOT_MISS += 1; _ev("SHOT_MISS", v.sys, "", p)
				if s.chk.size() > 40: s.chk.clear()
		if v.kind == "circle" and not s.pend.is_empty(): _commit(v, s, Vector3.INF)
		s.p = p; s.shown = shown
	if any_near: near_s[cur_area] = float(near_s.get(cur_area, 0.0)) + dt
	lock_t -= dt
	if lock_t <= 0.0:
		lock_t = 0.5
		_lockstep(pp)

## count the flight's held THROUGH / IN_MAP cases that are not at the perch it came down on (circling birds: every 20)
func _commit(v: Dictionary, s: Dictionary, rest_p: Vector3) -> void:
	for e in s.pend:
		var q: Vector3 = e[1]
		if rest_p != Vector3.INF and q.distance_to(rest_p) < (1.2 if e[0] == "THROUGH" else 1.5): continue
		k[e[0]] += 1; kind_n[e[0] + "_" + v.kind] = int(kind_n.get(e[0] + "_" + v.kind, 0)) + 1
		if e[0] == "THROUGH": _ev("THROUGH", v.sys, e[2], q)
		elif v.kind == "perch" and not s.get("im_logged", false): s.im_logged = true; _ev("IN_MAP", v.sys, "", q)
	s.pend.clear(); s.im_logged = false

func _wing(v: Dictionary) -> float:
	var wl = v.wl
	if wl == null or not is_instance_valid(wl): return 0.0
	var w := wl as Node3D
	if not w.is_visible_in_tree(): return 0.0
	return w.rotation.z + w.scale.x * 0.3

## the drawn surface under a resting bird: down the segment from 20 cm over its feet to 1.5 m under them, against every
## visible mesh near it (triangles; multimeshes where their transforms are kept in meta), birds' own meshes left out.
## Gap = feet - first upward-facing surface; a surface over the feet (up to 20 cm) is a sink.
var rest_wait: Array = []
func _rest_check(v: Dictionary, p: Vector3, _space: PhysicsDirectSpaceState3D, _pl: Node3D) -> void:
	if not census_done: rest_wait.append([v, p]); return       # the drawn-surface map is made once every bird is built
	var top := vis_top(p, 0.2, 1.5)
	if top == -INF: k.NOFLOOR = int(k.get("NOFLOOR", 0)) + 1; _ev("NOFLOOR", v.sys, "", p); return
	var gap := p.y - top
	if gap > 0.08: k.FLOAT += 1; _ev("FLOAT", v.sys, "%.0fcm %s" % [gap * 100.0, top_name], p)
	elif gap < -0.05: k.SINK += 1; _ev("SINK", v.sys, "%.0fcm %s" % [-gap * 100.0, top_name], p)

## the highest upward-facing drawn surface on the segment from `up` over p to `down` under it (-INF: none)
var top_name := ""
func vis_top(p: Vector3, up: float, down: float) -> float:
	if grid.is_empty(): _build_grid()
	var a := p + Vector3(0, up, 0); var b := p - Vector3(0, down, 0)
	var top := -INF
	var c := Vector2i(floori(p.x / 4.0), floori(p.z / 4.0))
	for e in grid.get(c, []):
		var ab: AABB = e[2]
		if p.x < ab.position.x - 0.05 or p.x > ab.end.x + 0.05 or p.z < ab.position.z - 0.05 or p.z > ab.end.z + 0.05: continue
		if ab.position.y > a.y or ab.end.y < b.y: continue
		var x: Transform3D = e[1]
		var inv := x.affine_inverse()
		var la := inv * a; var lb := inv * b
		var f: PackedVector3Array = _faces(e[0])
		var i := 0
		while i + 2 < f.size():
			var h = Geometry3D.segment_intersects_triangle(la, lb, f[i], f[i + 1], f[i + 2])
			if h != null:
				var n := (x.basis * (f[i + 1] - f[i]).cross(f[i + 2] - f[i])).normalized()
				var wy: float = (x * (h as Vector3)).y
				if absf(n.y) > 0.3 and wy > top: top = wy; top_name = e[3]
			i += 3
	return top

var grid := {}
var _fc := {}
func _faces(m: Mesh) -> PackedVector3Array:
	if not _fc.has(m): _fc[m] = m.get_faces()
	return _fc[m]

func _build_grid() -> void:
	var birdn := {}
	for v in views: birdn[(v.n as Node).get_instance_id()] = true
	grid[Vector2i(99999, 99999)] = []
	for g in Game.level.find_children("*", "GeometryInstance3D", true, false):
		if not (g as Node3D).is_visible_in_tree(): continue
		var own := false
		var q: Node = g
		for kk in 4:
			if q == null: break
			if birdn.has(q.get_instance_id()): own = true; break
			q = q.get_parent()
		if own: continue
		var items: Array = []
		if g is MeshInstance3D and (g as MeshInstance3D).mesh: items.append([(g as MeshInstance3D).mesh, (g as Node3D).global_transform])
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh and (g as MultiMeshInstance3D).multimesh.mesh:
			var xs = null
			for mk in ["use371_xfs", "xforms", "xfs"]:
				if g.has_meta(mk): xs = g.get_meta(mk); break
			if xs is Array:
				for x in xs:
					if x is Transform3D: items.append([(g as MultiMeshInstance3D).multimesh.mesh, (g as Node3D).global_transform * (x as Transform3D)])
		for it in items:
			var ab: AABB = (it[1] as Transform3D) * (it[0] as Mesh).get_aabb()
			if ab.size.length() > 300.0: continue
			var e := [it[0], it[1], ab, String(g.name) + "<" + String(g.get_parent().name)]
			for gx in range(floori(ab.position.x / 4.0), floori(ab.end.x / 4.0) + 1):
				for gz in range(floori(ab.position.z / 4.0), floori(ab.end.z / 4.0) + 1):
					(grid.get_or_add(Vector2i(gx, gz), []) as Array).append(e)

func _lockstep(pp: Vector3) -> void:
	var cs: Array = []
	for v in views:
		if v.kind != "circle" or not is_instance_valid(v.n): continue
		var n: Node3D = v.n
		if not n.is_visible_in_tree() or n.global_position.distance_to(pp) > 90.0: continue
		cs.append(v)
	for i in cs.size():
		for j in range(i + 1, cs.size()):
			if cs[i].sys != cs[j].sys: continue
			var a: Node3D = cs[i].n; var b: Node3D = cs[j].n
			var d := a.global_position.distance_to(b.global_position)
			if d > 25.0: continue
			var key := "%d_%d" % [a.get_instance_id(), b.get_instance_id()]
			var e: Array = lock.get(key, [d, d, t])
			e[0] = minf(e[0], d); e[1] = maxf(e[1], d)
			if t - float(e[2]) >= 10.0:
				k.LOCK_PAIRS += 1
				var sys: String = cs[i].sys
				var bs: Dictionary = by_sys.get(sys, { pairs = 0, rigid = 0 })
				bs.pairs += 1
				if float(e[1]) - float(e[0]) < 0.5: k.LOCK_RIGID += 1; bs.rigid += 1
				by_sys[sys] = bs
				e = [d, d, t]
			lock[key] = e

func _census() -> void:
	var c := {}
	for v in views:
		var a := _area((v.n as Node3D).global_position)
		var key := "%s/%s/%s" % [a, v.sys, v.kind]
		c[key] = int(c.get(key, 0)) + 1
	var ks := c.keys(); ks.sort()
	var lines := PackedStringArray()
	for kk in ks: lines.append("%s=%d" % [kk, c[kk]])
	print("[birds377-log] census ", ", ".join(lines))
	_ev("CENSUS", "", " ".join(lines), Vector3.ZERO)

func _med(a: Array) -> float:
	if a.is_empty(): return -1.0
	var b := a.duplicate(); b.sort()
	return float(b[b.size() / 2])

func _summary() -> void:
	var f := FileAccess.open(out + ".txt", FileAccess.WRITE)
	var s := "t %.0f\n" % t
	for kk in k: s += "%s %s\n" % [kk, str(snappedf(float(k[kk]), 0.01))]
	s += "SETTLE_MED %.1f SETTLE_N %d\n" % [_med(settle), settle.size()]
	s += "HOME_MED %.1f\n" % _med(home_s)
	s += "FLUSH_D_MED %.1f\n" % _med(flush_d)
	for kd in fly_s: s += "FLAP_SHARE_%s %.2f (fly %.0f s)\n" % [kd, flap_s[kd] / maxf(fly_s[kd], 0.01), fly_s[kd]]
	for kk in kind_n: s += "%s %d\n" % [kk, kind_n[kk]]
	for sy in by_sys: s += "LOCK_%s %d/%d\n" % [sy, by_sys[sy].rigid, by_sys[sy].pairs]
	for a in area_s: s += "AREA_%s %.0f near %.0f\n" % [a if a != "" else "none", area_s[a], near_s.get(a, 0.0)]
	f.store_string(s)
	print("[birds377-log] ", s.replace("\n", " | "))
