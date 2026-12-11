extends Node
## ping273 probe (`--ping273-probe[=out]`, with --no-title --no-bots --no-cutscenes --no-capture --save=<scratch>; add --no-ping273 for the old
## straight line only, which is measured either way): every washer / page in Game.level.pickup_spots, trail from each of the story zones'
## centres (the start areas) 12-200 m away. Per row: the straight line's dots and metres over a void (no floor within 3 m under) against the
## route's, and whether a route exists. Prints "[ping273]" rows and a per-find summary, writes them to out, quits.
const FROM_MIN := 12.0
const FROM_MAX := 200.0
const DOTS := 10
var out := ""
var only := ""
var dbg := false
var rows: Array = []
var _wait := 3.0
var _go := false

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--ping273-probe="): out = String(a).substr(16)
		if String(a).begins_with("--ping273-only="): only = String(a).substr(15)
		if String(a) == "--ping273-dbg": dbg = true

func _row(s: String) -> void:
	rows.append(s); print("[ping273] ", s)

func _physics_process(dt: float) -> void:
	if _go or Game.player == null or Game.level == null: return
	_wait -= dt
	if _wait > 0.0: return
	_go = true
	_run()

func _floor(p: Vector3, space: PhysicsDirectSpaceState3D) -> bool:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.6, 0), p - Vector3(0, 3.0, 0), 1)
	q.exclude = [Game.player.get_rid()]
	return not space.intersect_ray(q).is_empty()

## old straight line (dodger_ping.gd before ping273)
func _straight(from: Vector3, to: Vector3, space: PhysicsDirectSpaceState3D) -> Array:
	var flat := Vector3(to.x - from.x, 0, to.z - from.z)
	var dist := flat.length()
	var res := []
	if dist < 6.0: return res
	var dir := flat / dist
	var y := from.y
	for i in DOTS:
		var d := 2.2 + i * 2.4
		if d > dist - 2.0: break
		var p := from + dir * d
		p.y = y
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 3.0, 0), p - Vector3(0, 8.0, 0), 1)
		q.exclude = [Game.player.get_rid()]
		var hit := space.intersect_ray(q)
		if not hit.is_empty(): y = (hit.position as Vector3).y
		res.append(Vector3(p.x, y + 0.35, p.z))
	return res

## dots over a void, and metres of the polyline start -> dots that run over one (sampled every 0.5 m)
func _void(from: Vector3, dots: Array, space: PhysicsDirectSpaceState3D, tag := "") -> Array:
	var nd := 0; var m := 0.0; var hops := 0
	var prev := from
	for d in dots:
		var p: Vector3 = (d as Vector3) - Vector3(0, 0.35, 0)
		if not _floor(p, space):
			nd += 1
			if dbg and tag != "": print("[ping273-dbg]   ", tag, " DOT over void at ", p.snapped(Vector3(0.1, 0.1, 0.1)), " prev ", prev.snapped(Vector3(0.1, 0.1, 0.1)))
		var seg := prev.distance_to(p)
		if seg > 3.5 and prev != from:
			hops += 1; prev = p; continue      # a jump / glide / rail hop: no dots in the air
		var n := maxi(1, int(seg / 0.5))
		for i in n:
			var s := prev.lerp(p, (i + 0.5) / n)
			if not _floor(s, space):
				m += seg / n
				if dbg and tag != "": print("[ping273-dbg]   ", tag, " void at ", s.snapped(Vector3(0.1, 0.1, 0.1)), " seg ", prev.snapped(Vector3(0.1, 0.1, 0.1)), " -> ", p.snapped(Vector3(0.1, 0.1, 0.1)))
		prev = p
	return [nd, m, hops]

func _run() -> void:
	var P = load("res://scripts/level/ping273/ping273.gd")
	var g: Node = P.inst
	var space := Game.main.get_world_3d().direct_space_state
	var t0 := Time.get_ticks_msec()
	for ri in Game.level.rails.size(): Game.level.set_rail_locked(ri, false)   # free roam: every rail is open
	if g != null: g.bake_now()
	_row("graph: %s, %d surfaces, bake %d ms" % ["ready" if g != null and g.ready_ else "OFF", g.surfaces if g != null else 0, Time.get_ticks_msec() - t0])
	var starts := []
	for z in Game.level.zones:
		var c: Vector2 = z.rect.get_center()
		var st := Vector3(c.x, float(z.get("y", 0.0)) + 0.1, c.y)
		if g != null and g.ready_:
			var nn: int = g.node_near(st, 6, 3.0, 3.0)
			if nn >= 0: st = g._pos(nn)
		starts.append([String(z.id), st])
	var tot_old := 0.0; var tot_new := 0.0; var unreach := 0; var cases := 0
	var worst_ms := 0
	for sp in Game.level.pickup_spots:
		if sp.get("reward", false) or (only != "" and not (",%s," % only).contains("," + String(sp.id) + ",")): continue
		var to: Vector3 = sp.pos
		if dbg and g != null and g.ready_:
			var gb: int = g.node_near(to, 3, 3.5, 3.0)
			print("[ping273-dbg] goal ", sp.id, " ", to, " node ", g._pos(gb) if gb >= 0 else "none")
			var gx := int(floorf((to.x - g.ORG_X) / g.CELL)); var gz := int(floorf((to.z - g.ORG_Z) / g.CELL))
			for dz in range(-5, 6):
				var line := ""
				for dx in range(-5, 6):
					var cc: int = (gz + dz) * g.W + gx + dx
					var ls := []
					for k in g.cnt[cc]: ls.append("%.0f" % g.ys[cc * g.K + k])
					line += "%-9s" % ",".join(ls)
				print("[ping273-dbg]   ", line)
		if dbg and g != null and g.ready_ and sp.id == "w_gd2":
			for q in [Vector3(-67.5, 12.0, -61.5), Vector3(-66.5, 12.0, -61.5), Vector3(-67.5, 10.0, -59.5), Vector3(-67.5, 10.0, -63.5), Vector3(-67.5, 10.0, -64.5), Vector3(-65.5, 10.0, -61.5)]:
				var qn: int = g.node_near(q, 1, 0.6, 0.6)
				if qn < 0: print("[ping273-dbg] no node at ", q); continue
				g._expand(qn)
				var es := []
				for i in g._ne: es.append("%s(%.1f)" % [g._pos(g._en[i]).snapped(Vector3(0.1, 0.1, 0.1)), g._ec[i]])
				print("[ping273-dbg] edges from ", g._pos(qn), ": ", " ".join(es))
		var sum_old := 0.0; var sum_new := 0.0; var nd_old := 0; var nd_new := 0; var nu := 0; var nc := 0; var hp := 0; var nopath := []
		for s in starts:
			var from: Vector3 = s[1]
			var d := Vector2(from.x - to.x, from.z - to.z).length()
			if d < FROM_MIN or d > FROM_MAX: continue
			nc += 1
			var old := _straight(from, to, space)
			var vo := _void(from, old, space)
			var t1 := Time.get_ticks_msec()
			var nw = P.dots(from, to, DOTS, 2.2, 2.4, true) if g != null and g.ready_ else null
			var ms := Time.get_ticks_msec() - t1
			if g != null and g.partial and nw != null:
				nu += 1; nopath.append(String(s[0]) + "(partial, stuck %s)" % g._pos(g.last_best).snapped(Vector3(0.1, 0.1, 0.1)))
			if dbg and g != null:
				var pa: int = g.node_near(from, 3, 3.0, 2.0); var pb: int = g.node_near(to, 3, 3.5, 3.0)
				var pp: PackedInt32Array = g.find_path(pa, pb)
				print("[ping273-dbg] ", s[0], " a=", pa, " b=", pb, " path=", pp.size(), " exp=", g.last_expanded, " dots=", (nw.size() if nw != null else -1), " ms=", ms, " from=", from, " to=", to)
			worst_ms = maxi(worst_ms, ms)
			sum_old += vo[1]; nd_old += vo[0]
			if nw == null:
				nu += 1; nopath.append(s[0]); sum_new += vo[1]; nd_new += vo[0]
				if dbg and g != null and g.ready_:
					g.find_path(g.node_near(from, 3, 3.0, 2.0), g.node_near(to, 3, 3.5, 3.0), 30000, false)
					print("[ping273-dbg] NOROUTE ", s[0], " from ", from, " stuck at ", g._pos(g.last_best).snapped(Vector3(0.1, 0.1, 0.1)), " goal ", to, " expanded ", g.last_expanded)
				continue
			var vn := _void(from, nw, space, String(s[0]))
			sum_new += vn[1]; nd_new += vn[0]; hp += vn[2]
		_row("%-16s %s | %d starts | straight: %d dots, %.0f m over a void | route: %d dots, %.0f m over a void, %d hops | no route from %d%s" % [sp.id, (to as Vector3).snapped(Vector3(0.1, 0.1, 0.1)), nc, nd_old, sum_old, nd_new, sum_new, hp, nu, (" (" + ",".join(nopath) + ")") if nu > 0 else ""])
		tot_old += sum_old; tot_new += sum_new; unreach += nu; cases += nc
	_row("summary: %d trails, void metres straight %.0f -> route %.0f, no route %d, worst search %d ms, last search expanded %d" % [cases, tot_old, tot_new, unreach, worst_ms, g.last_expanded if g != null else 0])
	if g != null and g.ready_ and only == "": await _gate_cases(g)
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f: f.store_string("\n".join(rows) + "\n")
	get_tree().quit()

## each shut force-field gate: a route from 6 m before it to 6 m past it must not run through it while it is shut (a detour or none),
## and must exist (through it) once it has opened and its cells are rebaked
func _gate_cases(g: Node) -> void:
	var L = Game.level
	var bad := 0
	for id in (L.gates as Dictionary).keys():
		var gb = g.gates_baked.get(id)
		if gb == null: _row("gate %-12s not in the graph (no collider)" % id); continue
		var rect: Rect2 = gb.rect
		var c := rect.get_center()
		var off := Vector3(6, 0, 0) if rect.size.x < rect.size.y else Vector3(0, 0, 6)
		var y: float = (L.gates[id] as Node3D).global_position.y
		var a: int = g.node_near(Vector3(c.x, y, c.y) - off, 4, 2.0, 3.0); var b: int = g.node_near(Vector3(c.x, y, c.y) + off, 4, 2.0, 3.0)
		if a < 0 or b < 0: _row("gate %-12s no floor 6 m either side" % id); continue
		var res1 := _through(g, a, b, rect, gb)
		L.open_gate(id)
		await get_tree().create_timer(1.0).timeout
		g._gate_t = 0.0; g._watch_gates(0.5)
		var res2 := _through(g, a, b, rect, gb)
		var ok: bool = not res1[0] and res2[1] > 0
		if not ok: bad += 1
		_row("gate %-12s shut: route %d nodes, through the gate %s | open: route %d nodes, through %s | %s" % [id, res1[1], res1[0], res2[1], res2[0], "OK" if ok else "FAIL"])
	_row("gates: %d FAIL" % bad)

func _through(g: Node, a: int, b: int, rect: Rect2, gb: Dictionary) -> Array:
	var p: PackedInt32Array = g._route(a, b, true)    # the checked route (hops ray-checked, nodes in a shut gate banned)
	var thr := false
	for i in p.size():
		var q: Vector3 = g._pos(p[i])
		var q0: Vector3 = g._pos(p[maxi(i - 1, 0)])
		for k in 9:
			var m := q0.lerp(q, k / 8.0)
			if rect.grow(-0.9).has_point(Vector2(m.x, m.z)) and m.y > gb.y0 and m.y < gb.y1: thr = true
	if dbg and thr:
		var l := []
		for n in p: l.append(g._pos(n).snapped(Vector3(0.1, 0.1, 0.1)))
		print("[ping273-dbg] through: rect ", rect, " y ", gb.y0, "..", gb.y1, " route ", l)
	return [thr, p.size()]
