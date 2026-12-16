extends Node
## reach418 drop logger (`--reach418-drops=<tsv>`, `--reach418-tag=`, with a bot zone fight: --enemy-test=zone --story-from=<zone>
## --et-bot): where every pickup a bot drops (combat.pickups: sprockets, hull cells, ammo) comes to rest, and what became of it.
## A drop is judged when it first rests (on a floor, slow):
##   INSIDE  in solid level collision (a 0.15 m ball overlaps it)
##   HIGH    up on a roof / stack 3.8 m+ over Vesk's floor with no way up from him in ping273's walk graph
##   UNDER   under a deck / prop: less than 1.7 m clear above it (Vesk cannot stand over it)
##   EDGE    came to rest 2 m+ below the floor under where it was dropped, 2.5 m+ below Vesk's floor, no way there in the graph
## A drop that never rests (sprockets fly in to Vesk, through anything) is "pulled"; one that fell out of the world, VOID.
##   NOSTAND no floor Vesk fits on within 2.5 m of it, at its level
## and its end: taken (by Vesk), timeout (25 s), void (fell out of the world), wallet (wallet313 sent it back to Vesk).
## Columns: tag t kind sx sy sz rx ry rz verdict end guard
## `--reach418-dropsweep` (with --no-bots --no-title --no-cutscenes): no fight; repair cells are dropped the way a bot drops them,
## on a 3 m grid over every fight zone's rect: from 1 m over the floor nearest the zone's level (a ground bot) and from 4 m over
## the top surface (a hornet), Vesk parked in another zone, 200 at a time; each is judged where it rests, then taken away.
var out := ""
var tag := ""
var _f: FileAccess
var _seen := {}      # node id -> { kind, s, judged, r, flags, last_t, last_p }
var _t := 0.0
var _ex: Array[RID] = []
var n_judged := 0
var n_bad := 0

func _ready() -> void:
	process_physics_priority = 200
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--reach418-drops="): out = a.substr(17)
		elif a.begins_with("--reach418-tag="): tag = a.substr(15)
	if out != "": _f = FileAccess.open(out, FileAccess.WRITE)
	if _f: _f.store_line("tag\tt\tkind\tsx\tsy\tsz\trx\try\trz\tverdict\tend\tguard")

var sweep := OS.get_cmdline_user_args().has("--reach418-dropsweep")
## drop458: the sweep keeps ~40 cells in the air at once, and debris236 keeps at most 8 loose drops older than 1.5 s (it ages
## the rest to their fade, p.t = 23.5), so the "p.t > 6 s" cut below judged them mid-air: every "slow(...)" row of the beta
## sweeps. The sweep now turns that tidy-up off (it measures where drops come to rest); `--r418-keepcap` keeps it.
var _sw: Array = []      # [zone id, pos, park]
var _sw_i := -1
var _sw_wait := 0.0

func _physics_process(dt: float) -> void:
	_t += dt
	var cb = Game.combat
	if cb == null or Game.player == null: return
	if _ex.is_empty(): _ex = [Game.player.get_rid()]
	if sweep: _sweep(dt, cb)
	var live := {}
	for p in cb.pickups:
		var n: Node3D = p.node
		if not is_instance_valid(n): continue
		var id := n.get_instance_id()
		live[id] = true
		if not _seen.has(id):
			_seen[id] = { kind = p.kind, s = n.global_position, sf = _floor_y(n.global_position), judged = false, r = Vector3.ZERO, v = "", last_t = 0.0, last_p = n.global_position, g = String(p.get("r418", "")) }
		var e: Dictionary = _seen[id]
		e.last_t = float(p.t); e.last_p = n.global_position; e.g = String(p.get("r418", e.g))
		if e.judged: continue
		var v: Vector3 = p.vel
		# at rest: slow, on a floor (a drop flying in to Vesk is not judged: it gets there through anything)
		if v.length() < 1.5 and float(p.t) > 0.4 and _floor_y(n.global_position, 0.35) > -1e8: _judge(e, n.global_position)
		if sweep and not e.judged and float(p.t) > 6.0:
			_judge(e, n.global_position)
			var fy := _floor_y(n.global_position, 3.0)
			e.v = "slow(v %.1f fl %.2f)%s" % [v.length(), n.global_position.y - fy if fy > -1e8 else 9.9, "" if e.v == "ok" else "," + String(e.v)]
		if sweep and (e.judged or float(p.t) > 6.0):
			if e.judged: e.last_t = 0.0
			p.t = 99.0   # done with it: combat frees it next tick (timeout)
	for id in _seen.keys():
		if live.has(id): continue
		var e: Dictionary = _seen[id]
		if not e.judged and sweep: e.v = "unrested"; e.r = e.last_p
		if not e.judged and not sweep: e.v = "pulled" if (e.last_p as Vector3).y > -38.0 else "VOID"; e.r = e.last_p
		var end := "taken" if not sweep else "-"
		if float(e.last_t) > 24.8: end = "timeout"
		elif (e.last_p as Vector3).y < -38.0: end = "void"
		_write(e, end)
		_seen.erase(id)

func _sweep(dt: float, cb) -> void:
	if _sw_i < 0:
		if _sw_wait == 0.0 and not OS.get_cmdline_user_args().has("--r418-keepcap"):
			var d236: Node = Game.level.get_node_or_null("Debris236") if Game.level else null
			if d236: d236.set_process(false); d236.set_physics_process(false); print("[reach418] sweep: debris236 tidy-up off")
		_sw_wait += dt
		if _sw_wait < 3.0: return
		_sw_i = 0
		Game.player.set_physics_process(false)   # parked: he stays where he is put
		var zs: Array = Game.level.get("zones") if "zones" in Game.level else []
		for z in zs:
			var r: Rect2 = z.rect
			var zy: float = float(z.get("y", 0.0))
			# park Vesk in the zone farthest from this one
			var far := Vector3.ZERO; var fd := -1.0
			for o in zs:
				var oc: Vector2 = (o.rect as Rect2).get_center()
				var dd := oc.distance_to(r.get_center())
				if dd > fd: fd = dd; far = Vector3(oc.x, float(o.get("y", 0.0)) + 1.0, oc.y)
			var x := r.position.x + 1.5
			while x < r.end.x:
				var zz := r.position.y + 1.5
				while zz < r.end.y:
					var g := _floor_near_y(Vector3(x, zy, zz))
					if g > -1e8: _sw.append([String(z.id), Vector3(x, g + 1.0, zz), far, zy])
					var top := _floor_y(Vector3(x, zy + 14.0, zz), 20.0)
					if top > -1e8: _sw.append([String(z.id) + ":air", Vector3(x, top + 4.0, zz), far, zy])
					zz += 3.0
				x += 3.0
		# drop458: `--r418-near=x,z;x,z` keeps only samples within 1 m of those spots, `--r418-rep=N` drops each N times
		var near: Array = []; var rep := 1
		for ar in OS.get_cmdline_user_args():
			if ar.begins_with("--r418-near="):
				for w in ar.substr(12).split(";"): near.append(Vector2(float(w.get_slice(",", 0)), float(w.get_slice(",", 1))))
			elif ar.begins_with("--r418-rep="): rep = int(ar.substr(11))
		if not near.is_empty():
			var keep: Array = []
			for e in _sw:
				var q: Vector3 = e[1]
				if near.any(func(n): return Vector2(q.x, q.z).distance_to(n) < 1.0):
					for i in rep: keep.append(e)
			_sw = keep
		print("[reach418] drop sweep: %d drops over %d zones" % [_sw.size(), zs.size()])
		return
	if cb.pickups.size() > 40: return
	if _sw_i >= _sw.size():
		if cb.pickups.is_empty():
			for id in _seen: _write(_seen[id], "-")
			_seen.clear()
			print("[reach418] drop sweep done: judged %d, flagged %d" % [n_judged, n_bad])
			get_tree().quit()
		return
	var park: Vector3 = _sw[_sw_i][2]
	Game.player.global_position = park; Game.player.velocity = Vector3.ZERO; Game.player.set("respawn_pos", park)
	for k in 200:
		if _sw_i >= _sw.size(): break
		tag = _sw[_sw_i][0]
		var before: int = cb.pickups.size()
		cb.drop_cell(_sw[_sw_i][1])
		if cb.pickups.size() > before:
			var n: Node3D = cb.pickups[before].node
			var rp := _ref_near(_sw[_sw_i][1], float(_sw[_sw_i][3]))
			if rp != Vector3.INF: cb.pickups[before].r418_ref = rp   # reach418's guard: where Vesk would stand (he is parked elsewhere)
			_seen[n.get_instance_id()] = { kind = "cell", s = _sw[_sw_i][1], sf = _floor_y(_sw[_sw_i][1]), refp = cb.pickups[before].get("r418_ref", Vector3.INF), judged = false, r = Vector3.ZERO, v = "", last_t = 0.0, last_p = _sw[_sw_i][1], g = "", tag = tag }
		_sw_i += 1

## where Vesk would stand in the fight under a sweep drop: the zone-level floor right under it, or (drop437) when a prop or a
## deck covers that spot, the nearest zone-level floor he fits on within 6 m (before drop437 the sweep then judged and guarded
## the drop against Vesk parked in a zone ~90 m away; `--r418-oldref` keeps that)
func _ref_near(s: Vector3, zy: float) -> Vector3:
	var zf := _floor_near_y(Vector3(s.x, zy, s.z))
	if zf > -1e8: return Vector3(s.x, zf, s.z)
	if OS.get_cmdline_user_args().has("--r418-oldref"): return Vector3.INF
	for r in [1.0, 2.0, 3.0, 4.5, 6.0]:
		for k in 8:
			var a := TAU * k / 8.0
			var c := Vector3(s.x + sin(a) * r, zy, s.z + cos(a) * r)
			var f := _floor_near_y(c)
			if f > -1e8 and absf(f - zy) < 3.0: return Vector3(c.x, f, c.z)
	return Vector3.INF

## the floor nearest height y at (x, z) where Vesk fits (a ground bot's floor), or -1e9
func _floor_near_y(p: Vector3) -> float:
	var ss := Game.main.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new(); cap.radius = 0.4; cap.height = 1.6
	var from := p + Vector3(0, 3.0, 0)
	for k in 4:
		var q := PhysicsRayQueryParameters3D.create(from, p - Vector3(0, 4.0, 0)); q.collision_mask = 1; q.exclude = _ex
		var h := ss.intersect_ray(q)
		if h.is_empty(): return -1e9
		var hp: Vector3 = h.position
		var sq := PhysicsShapeQueryParameters3D.new(); sq.shape = cap; sq.transform = Transform3D(Basis(), hp + Vector3(0, 0.95, 0)); sq.collision_mask = 1; sq.exclude = _ex
		if (h.normal as Vector3).y > 0.7 and ss.intersect_shape(sq, 1).is_empty(): return hp.y
		from = hp - Vector3(0, 0.05, 0)
	return -1e9

func _judge(e: Dictionary, at: Vector3) -> void:
	e.judged = true; e.r = at
	var ss := get_viewport().world_3d.direct_space_state if get_viewport().world_3d else Game.main.get_world_3d().direct_space_state
	var fl: Array = []
	var sh := SphereShape3D.new(); sh.radius = 0.06
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = sh; q.transform = Transform3D(Basis(), at + Vector3(0, 0.08, 0)); q.collision_mask = 1; q.exclude = _ex
	if not ss.intersect_shape(q, 1).is_empty(): fl.append("INSIDE")
	# HIGH: up on something (a roof, a stack) well over the floor round it, and the walk graph has no way up there
	var vp: Vector3 = e.get("refp", Vector3.INF)
	if vp == Vector3.INF: vp = Game.player.global_position
	var vf: float = _floor_y(vp + Vector3(0, 1.0, 0), 4.0)
	if vf > -1e8 and at.y - vf > 3.8 and not _graph_ok(vp, at): fl.append("HIGH")
	var up := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.15, 0), at + Vector3(0, 1.7, 0)); up.collision_mask = 1; up.exclude = _ex; up.hit_from_inside = false
	if not ss.intersect_ray(up).is_empty(): fl.append("UNDER")
	if float(e.sf) > -1e8 and float(e.sf) - at.y > 2.0 and vf > -1e8 and vf - at.y > 2.5 and not _graph_ok(vp, at): fl.append("EDGE")   # off the deck it was dropped over, below Vesk's level too
	if not _stand_near(ss, at): fl.append("NOSTAND")
	e.v = ",".join(fl) if not fl.is_empty() else "ok"
	n_judged += 1
	if not fl.is_empty(): n_bad += 1

## the walk graph (ping273) has a way from the floor at `from` up to the surface at `to`
func _graph_ok(from: Vector3, to: Vector3) -> bool:
	var g: Node = preload("res://scripts/level/ping273/ping273.gd").inst
	if g == null: return true
	if not g.get("ready_"): g.call("bake_now")
	var b: int = g.call("node_near", to, 1, 1.0, 1.0)
	if b < 0: return false
	var a: int = g.call("node_near", from, 3, 2.0, 2.0)
	if a < 0: return true
	var path: PackedInt32Array = g.call("find_path", a, b, 20000, true)
	return path.size() > 0 and not bool(g.get("partial"))

## the floor under p within `down` m (-1e9: none)
func _floor_y(p: Vector3, down := 30.0) -> float:
	var ss := Game.main.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.25, 0), p - Vector3(0, down, 0)); q.collision_mask = 1; q.exclude = _ex
	var h := ss.intersect_ray(q)
	return (h.position as Vector3).y if not h.is_empty() else -1e9

## drop458: the rings were 1 / 2 / 2.5 m in 8 directions, which missed the middle of a 1.2 m alley (beta 63's plaza NOSTAND,
## a cell behind a stall that reach418's guard, searching every 0.5 m, rightly called reachable); now every 0.5 m, 8-16
## directions, like the guard. `--r418-coarse` = the old rings.
var _coarse := OS.get_cmdline_user_args().has("--r418-coarse")
func _stand_near(ss: PhysicsDirectSpaceState3D, at: Vector3) -> bool:
	var cap := CapsuleShape3D.new(); cap.radius = 0.4; cap.height = 1.6
	for ring in ([0.0, 1.0, 2.0, 2.5] if _coarse else [0.0, 0.5, 1.0, 1.5, 2.0, 2.5]):
		var nk: int = (1 if ring == 0.0 else 8) if _coarse else (1 if ring == 0.0 else int(maxf(8.0, ring * 6.0)))
		for k in nk:
			var a := TAU * k / float(nk)
			var c := at + Vector3(sin(a) * ring, 0, cos(a) * ring)
			var rq := PhysicsRayQueryParameters3D.create(c + Vector3(0, 1.2, 0), c - Vector3(0, 2.0, 0)); rq.collision_mask = 1; rq.exclude = _ex
			var h := ss.intersect_ray(rq)
			if h.is_empty() or (h.normal as Vector3).y < 0.7: continue
			var q := PhysicsShapeQueryParameters3D.new(); q.shape = cap; q.transform = Transform3D(Basis(), (h.position as Vector3) + Vector3(0, 0.95, 0)); q.collision_mask = 1; q.exclude = _ex
			if ss.intersect_shape(q, 1).is_empty(): return true
	return false

func _write(e: Dictionary, end: String) -> void:
	if _f == null: return
	var s: Vector3 = e.s; var r: Vector3 = e.r
	_f.store_line("%s\t%.1f\t%s\t%.2f\t%.2f\t%.2f\t%.2f\t%.2f\t%.2f\t%s\t%s\t%s" % [String(e.get("tag", tag)), _t, e.kind, s.x, s.y, s.z, r.x, r.y, r.z, e.v, end, e.g])
	_f.flush()

func _exit_tree() -> void:
	for id in _seen: _write(_seen[id], "alive")
	if _f: _f.flush()
	print("[reach418] drops judged %d, flagged %d" % [n_judged, n_bad])
