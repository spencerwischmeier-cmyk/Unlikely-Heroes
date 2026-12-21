extends Node
## finds495 explorer probe (`--finds495-probe=<out.txt> --finds495-routes=<dir of reach418_route.gd files>`, with --no-title
## --no-bots --no-cutscenes --no-capture --no-audio-guard --save=<scratch>). Two tables:
##   FIND    every placed washer / page / cache: how far off the recorded routes it is (metres to walk in ping273's graph), how long
##           the routes show it (on screen in the play camera with a clear line, 30 m), and what leads there: laid sprockets and
##           crates within 14 m, a chalk / Dodger-line spot within 14 m
##   POCKET  the places a curious player ends up: local ends of the walk graph (farthest from the routes within 9 m) at least
##           12 m of walking off any route, and the distance from each to the nearest reward (washer, cache, laid sprocket, crate).
##           A pocket with nothing within 8 m is an EMPTY one.
const P273 := preload("res://scripts/level/ping273/ping273.gd")
const OFF := 12.0
const RAD := 9.0
const PAY := 8.0
var out := ""
var dir := ""
var rows: Array = []
var _wait := 4.0

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--finds495-probe="): out = a.substr(17)
		elif a.begins_with("--finds495-routes="): dir = a.substr(18)

func _row(s: String) -> void: rows.append(s); print("[finds495] ", s)

func _physics_process(dt: float) -> void:
	if Game.player == null or Game.level == null: return
	_wait -= dt
	if _wait > 0.0: return
	set_physics_process(false)
	_run()

func _f(v: Vector3) -> String: return "%.1f, %.1f, %.1f" % [v.x, v.y, v.z]

func _run() -> void:
	var L: Node = Game.level
	Game.complete("yard")
	for r in L.get("rails"): r["locked"] = false
	var g: Node = P273.inst
	g.call("bake_now")
	var ss := Game.main.get_world_3d().direct_space_state
	var ex: Array[RID] = [Game.player.get_rid()]
	var route: Array = []
	var d := DirAccess.open(dir)
	for fn in d.get_files():
		if not fn.ends_with(".tsv"): continue
		var f := FileAccess.open(dir.path_join(fn), FileAccess.READ); f.get_line()
		while not f.eof_reached():
			var c := f.get_line().split("\t")
			if c.size() < 11: continue
			var tv := tan(deg_to_rad(float(c[10])) * 0.5) * 0.92
			route.append([Vector3(float(c[1]), float(c[2]), float(c[3])), Vector3(float(c[4]), float(c[5]), float(c[6])),
				Vector3(float(c[7]), float(c[8]), float(c[9])).normalized(), tv * 16.0 / 9.0, tv])
	# distance from the routes over the graph
	var K: int = g.K
	var gd := PackedFloat32Array(); gd.resize(P273.W * P273.H * K); gd.fill(INF)
	g._hs = 0
	for r in route:
		var a: int = g.node_near(r[0], 1, 2.0, 1.0)
		if a >= 0 and gd[a] > 0.0: gd[a] = 0.0; g._heap_push(a, 0.0)
	var reached: Array = []
	var done := {}
	while g._hs > 0:
		var u: int = g._heap_pop()
		if done.has(u): continue
		done[u] = true; reached.append(u)
		g._expand(u)
		for i in g._ne:
			var v: int = g._en[i]
			var c: float = gd[u] + g._ec[i]
			if c < gd[v]: gd[v] = c; g._heap_push(v, c)
	# rewards
	var pay: Array = []     # [pos, label]
	for s in L.pickup_spots:
		if not s.get("reward", false): pay.append([s.pos, "%s:%s" % [s.kind, s.id], true])
	var sec: Node = L.find_child("Secrets", true, false)
	for c in sec.caches: pay.append([c.pos, "cache:" + str(c.id), true])
	var nf := pay.size()
	for hn in ["DocksAnim", "MastFX", "TerraceLife", "GardenLife"]:
		var h: Node = L.find_child(hn, true, false)
		if h == null: continue
		var k := 0
		for s in h.sprockets:
			var n = s.get("node", s.get("n"))
			if n is Node3D and is_instance_valid(n): pay.append([(n as Node3D).global_position, "%s_%s" % [hn, s.get("id", str(k))], false])
			k += 1
	var ci := 0
	for c in get_tree().get_nodes_in_group("crate"):
		if c is Node3D and not c.is_in_group("hazard") and not c.has_meta("no_ping"): pay.append([(c as Node3D).global_position, String(c.name), false]); ci += 1
	var menus: Node = Game.main.get_node_or_null("Menus")
	_row("route samples %d, graph surfaces reached %d, rewards %d (%d crates)" % [route.size(), reached.size(), pay.size(), ci])
	_row("FIND\tpos\tarea\toff_route_m\tseen_s\tturn_s\tsprockets14\tcrates14\thint14")
	for i in nf:
		var p: Vector3 = pay[i][0]
		var n: int = g.node_near(p, 2, 3.0, 2.0)
		var seen := 0; var turn := 0
		for r in route:
			var v: Vector3 = p - r[1]; var dd := v.length()
			if dd < 30.0 and dd > 0.5:
				var z := v.dot(r[2])
				if z > 0.3:
					var rt := (r[2] as Vector3).cross(Vector3.UP).normalized(); var up := rt.cross(r[2])
					if absf(v.dot(rt) / z) < float(r[3]) and absf(v.dot(up) / z) < float(r[4]) and _clear(ss, ex, r[1], p): seen += 1
			var hd: Vector3 = r[0] + Vector3(0, 1.5, 0)
			if hd.distance_to(p) < 20.0 and _clear(ss, ex, hd, p): turn += 1
		var sp := 0; var cr := 0
		for q in pay:
			if q[2] or (q[0] as Vector3).distance_to(p) > 14.0: continue
			if String(q[1]).begins_with("Crate"): cr += 1
			else: sp += 1
		var hint := "-"
		for l in sec.lines: if (l.pos as Vector3).distance_to(p) < 14.0: hint = str(l.key)
		_row("%s\t%s\t%s\t%.0f\t%.1f\t%.1f\t%d\t%d\t%s" % [pay[i][1], _f(p), _area(menus, p), gd[n] if n >= 0 else -1.0, seen * 0.25, turn * 0.25, sp, cr, hint])
	# pockets
	var far: Array = reached.filter(func(u): return gd[u] >= OFF and gd[u] < 400.0)
	far.sort_custom(func(a, b): return gd[a] > gd[b])
	var ends: Array = []
	for u in far:
		var p: Vector3 = g._pos(u)
		var ok := true
		for e in ends: if (e[0] as Vector3).distance_to(p) < RAD: ok = false; break
		if not ok: continue
		# a local end: nobody within RAD (same level or so) lies farther out
		for w in far:
			if gd[w] <= gd[u] + 0.01: break
			if (g._pos(w) as Vector3).distance_to(p) < RAD: ok = false; break
		if ok: ends.append([p, gd[u], u])
	_row("POCKET\tpos\tarea\toff_route_m\tnearest_reward\tdist\twalls8\troom\tback\ton\tnear_route")
	var empty := 0
	for e in ends:
		var p: Vector3 = e[0]
		var bd := INF; var bn := ""
		for q in pay:
			var dd: float = (q[0] as Vector3).distance_to(p + Vector3(0, 0.8, 0))
			if dd < bd: bd = dd; bn = q[1]
		var walls := 0
		for k in 8:
			var a := TAU * k / 8.0
			if not _clear(ss, ex, p + Vector3(0, 1.2, 0), p + Vector3(sin(a) * 5.0, 1.2, cos(a) * 5.0)): walls += 1
		var room := 0
		for w in far: if (g._pos(w) as Vector3).distance_to(p) < 3.0: room += 1
		var pth: PackedInt32Array = g.find_path(e[2], g.node_near(route[0][0], 2, 3.0, 2.0), 60000, true)
		var back: bool = pth.size() > 1 and not bool(g.partial)
		if bd > PAY: empty += 1
		var dq := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.5, 0), p - Vector3(0, 1, 0)); dq.exclude = ex; dq.collision_mask = 1
		var dh := ss.intersect_ray(dq)
		var on := "?"
		if not dh.is_empty():
			var cn: CollisionObject3D = dh.collider
			var so: Object = cn.shape_owner_get_owner(cn.shape_find_owner(dh.shape))
			var sz := "-"
			if so is CollisionShape3D and (so as CollisionShape3D).shape is BoxShape3D: sz = "%.1fx%.1fx%.1f" % [so.shape.size.x, so.shape.size.y, so.shape.size.z]
			on = "%s [%s]" % [str(L.get_path_to(cn)).right(60), sz]
		var nr := INF
		for r in route: nr = minf(nr, (r[0] as Vector3).distance_to(p))
		_row("%s\t%s\t%s\t%.0f\t%s\t%.1f\t%d/8\t%d\t%s\t%s\t%.0f" % ["EMPTY" if bd > PAY else "paid", _f(p), _area(menus, p), e[1], bn, bd, walls, room, "yes" if back else "NO", on, nr])
	_row("TOTAL pockets %d, empty %d" % [ends.size(), empty])
	# the moved crates: standing on their floor, clear of everything else, and a way there from the routes and back
	for m in preload("res://scripts/level/finds495/finds495.gd").CRATES:
		var c: Node3D = null
		for n in get_tree().get_nodes_in_group("crate"): if n is Node3D and (n as Node3D).global_position.distance_to(m[1]) < 0.3: c = n
		if c == null: _row("MOVED\t%s\tno crate there" % _f(m[1])); continue
		var ex2: Array[RID] = [ex[0], (c as CollisionObject3D).get_rid()]
		var best := INF; var node := -1
		for k in 16:
			var nn: int = g.node_near(m[1] + Vector3(sin(TAU * k / 16.0), 0, cos(TAU * k / 16.0)) * 1.8, 0, 0.8, 0.8)
			if nn >= 0 and gd[nn] < best: best = gd[nn]; node = nn
		var pb: PackedInt32Array = g.find_path(node, g.node_near(route[0][0], 2, 3.0, 2.0), 60000, true) if node >= 0 else PackedInt32Array()
		_row("MOVED\t%s\tbig %s\tfits %s\toff_route %.0f m\tway back %s" % [_f(m[1]), c.get("big"), _fits(ss, ex2, m[1]), best, pb.size() > 1 and not bool(g.partial)])
	# where a crate can stand: `--finds495-fit=x,y,z;x,y,z`: the open floor spots within 4 m a 1.8 m box fits on, nearest first
	for a in OS.get_cmdline_user_args():
		if not a.begins_with("--finds495-fit="): continue
		for t in a.substr(15).split(";", false):
			var c := t.split(","); var p := Vector3(float(c[0]), float(c[1]), float(c[2]))
			var fits: Array = []
			for i in range(-8, 9):
				for j in range(-8, 9):
					var at := p + Vector3(i * 0.5, 0, j * 0.5)
					if at.distance_to(p) <= 4.0 and _fits(ss, ex, at): fits.append(at)
			fits.sort_custom(func(u, v): return u.distance_to(p) < v.distance_to(p))
			_row("FIT\t%s\t%d spots\t%s" % [_f(p), fits.size(), "  |  ".join(fits.slice(0, 8).map(_f))])
	_row("REWARD list")
	for q in pay: _row("R\t%s\t%s\t%s" % [q[1], _f(q[0]), _area(menus, q[0])])
	var o := FileAccess.open(out, FileAccess.WRITE)
	if o: o.store_string("\n".join(rows) + "\n"); o.close()
	get_tree().quit()

func _area(m: Node, p: Vector3) -> String:
	if m == null: return "?"
	var i: int = m._area_at(p)
	return str(m.FIND_AREAS[i].name) if i >= 0 else "-"

func _clear(ss: PhysicsDirectSpaceState3D, ex: Array[RID], from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to); q.exclude = ex; q.collision_mask = 1
	var h := ss.intersect_ray(q)
	return h.is_empty() or (h.position as Vector3).distance_to(to) < 0.6

func _fits(ss: PhysicsDirectSpaceState3D, ex: Array[RID], p: Vector3) -> bool:
	var b := BoxShape3D.new(); b.size = Vector3(1.8, 1.4, 1.8)
	var sq := PhysicsShapeQueryParameters3D.new(); sq.shape = b; sq.transform = Transform3D(Basis(), p + Vector3(0, 0.85, 0)); sq.exclude = ex; sq.collision_mask = 1
	if not ss.intersect_shape(sq, 1).is_empty(): return false
	for k in 9:
		var e := p + (Vector3(sin(TAU * k / 8.0) * 1.0, 0, cos(TAU * k / 8.0) * 1.0) if k < 8 else Vector3.ZERO)
		var q := PhysicsRayQueryParameters3D.create(e + Vector3(0, 0.3, 0), e - Vector3(0, 0.3, 0)); q.exclude = ex; q.collision_mask = 1
		var h := ss.intersect_ray(q)
		if h.is_empty() or absf((h.position as Vector3).y - p.y) > 0.06: return false
	return true
