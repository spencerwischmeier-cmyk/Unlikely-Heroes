extends Node
## l1083 probe (`--l1083-probe`, on a finished save, headless): puts a townsperson on every bench seat, one of each species in turn, and
## measures the body as drawn (its own mesh, skinned here in the pose the skeleton has) against the bench's own boards; then everyone
## who stands at a stall against the floor. Prints one L1083 line a person. Ends the game.
const SL := preload("res://scripts/level/sitlean373/sitlean373.gd")
const U := preload("res://scripts/level/use371/use371.gd")
const G := 0.02                 # cell of the height maps, m
var bench: Dictionary = {}       # Vector2i cell (bench space) -> top of what is drawn there below 0.6 m
var pose := {}                   # skeleton id -> Array of its bones as drawn (after the modifiers)
var crowd: Node

func _ready() -> void: _run.call_deferred()
func _wait(s: float) -> void: await get_tree().create_timer(s, false).timeout

func _run() -> void:
	while not (Game.story != null and Game.is_complete("yard") and not Game.input_locked and Game.player != null): await _wait(0.5)
	while U.inst == null or not U.inst.ready_ or SL.inst == null or not SL.inst.built: await _wait(0.5)
	await _wait(6.0)
	crowd = U.inst.crowd
	if OS.get_cmdline_user_args().has("--l1083-shove"): await _shove(); await _done(); return
	if OS.get_cmdline_user_args().has("--l1083-stalls"):      # only those who stand, the market first: they are hidden far from him
		for at in [Vector3(-90, 0.3, 46), Vector3(-72, 0.3, 45), Vector3(-66, 9.1, -8), Vector3(-72, 9.1, -40)]:
			Game.player.global_position = at; Game.player.velocity = Vector3.ZERO
			await _wait(4.0)
			print("L1083 AT ", at); _stalls()
			for p in crowd.people:
				if p.get("keeper", false) and p.pos.distance_to(at) < 40.0:
					var foot := 9e9
					for v in _body(p.node): foot = minf(foot, v.y)
					print("L1083 KEEPER %s %s %s %s | feet over their floor %.1f cm" % [p.species, p.pos.snapped(Vector3.ONE * 0.1), p.state, p.anim, (foot - p.pos.y) * 100.0])
		await _angler(); await _done(); return
	_bench()
	print("L1083 bench cells ", bench.size(), " top ", bench.values().max())
	var by := {}
	for i in U.inst.spots.size():
		var s: Dictionary = U.inst.spots[i]
		if s.kind == "bench": by.get_or_add((s.prop.c as Vector3).snapped(Vector3.ONE * 0.1), []).append(i)
	print("L1083 benches ", by.keys())
	var used := {}
	var turn := 0
	U.inst.set_physics_process(false)      # nobody gives a seat up while they are measured
	for at: Vector3 in by:
		var s0: Dictionary = U.inst.spots[by[at][0]]
		Game.player.global_position = (s0.pos as Vector3) - (s0.face as Vector3) * -5.0 + Vector3(0, 0.3, 0); Game.player.velocity = Vector3.ZERO
		await _wait(1.5)
		for round_ in 2:
			var on: Array = []
			for i: int in by[at]:
				var s: Dictionary = U.inst.spots[i]
				if s.who != null: U._release(s.who)
				var want: String = ["cit_goat", "cit_bird", "cit_frog", "cit_mole"][turn % 4]
				var pick = null
				for p in crowd.people:
					if used.has(p.node.get_instance_id()) or p.role == "evac" or p.has("sl") or p.has("u371") or p.keys().any(func(q): return String(q).begins_with("l495")) or p.state == "gone" or String(p.species).trim_prefix("cit_") != want.trim_prefix("cit_"): continue
					if pick == null or p.pos.distance_to(s.pos) < pick.pos.distance_to(s.pos): pick = p
				if pick == null: print("L1083 nobody left of ", want); turn += 1; continue
				used[pick.node.get_instance_id()] = true
				pick.layer = s.layer; pick.pos = s.pos; pick.node.global_position = s.pos; pick.path = PackedVector3Array(); pick.want_path = false; pick.flee_from = Vector3.ZERO; pick.lib = true
				s.who = pick; pick.u371 = i; pick.u371_on = false; s.rest_until = 0.0
				SL.arrive(crowd, pick, s); pick.t = 30.0
				if pick.has("sl"): pick.sl.clip = SL.SEATS.bench[(turn / 4) % 2]; _reseat(pick, s); on.append([pick, s])
				turn += 1
			for k in 11:
				await _wait(0.5)
				for o in on: if o[0].has("sl"): o[0].t = 30.0
			for o in on: _watch(o[0].node)
			for k in 3:
				await _wait(0.5)
				for o in on: _seated(o[0], o[1], k)
			for o in on: U._release(o[0]); crowd._react(o[0], "idle", 1.0)
	U.inst.set_physics_process(true)
	_stalls()
	await _done()

func _done() -> void:
	print("L1083 END"); get_tree().quit()

## SL.arrive drew one of the two clips; ask for the other and solve that one's place
func _reseat(p: Dictionary, s: Dictionary) -> void:
	var k: float = (p.node as Node3D).scale.y
	var off := SL.seat_for(p, p.sl.clip, k, s)
	var sl: Dictionary = s.sl
	var tw: Vector3 = (sl.o as Vector3) + (sl.ax as Vector3) * float(sl.x) + (sl.az as Vector3) * (float(sl.back0) + float(sl.back_d) - off.y)
	tw.y = float((s.pos as Vector3).y) + off.x
	p.sl.tw = tw

## the kit bench as drawn on PC, seen from above: the highest upward face in each cell, armrests and backrest left out
func _bench() -> void:
	var m: Node3D = load(SL.BENCH_GLB).instantiate()
	load("res://scripts/level/seat584/seat584.gd").dress("bench", m)
	for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
		var xf := Transform3D(); var n: Node = mi
		while n != m: xf = (n as Node3D).transform * xf; n = n.get_parent()
		var f := mi.mesh.get_faces()
		for i in range(0, f.size(), 3):
			var a := xf * f[i]; var b := xf * f[i + 1]; var c := xf * f[i + 2]
			var nn := (c - a).cross(b - a).normalized()
			if absf(nn.y) < 0.5 or maxf(a.y, maxf(b.y, c.y)) > 0.55: continue
			var x0 := floori(minf(a.x, minf(b.x, c.x)) / G); var x1 := floori(maxf(a.x, maxf(b.x, c.x)) / G)
			var z0 := floori(minf(a.z, minf(b.z, c.z)) / G); var z1 := floori(maxf(a.z, maxf(b.z, c.z)) / G)
			for x in range(x0, x1 + 1):
				for z in range(z0, z1 + 1):
					var q := Vector2((x + 0.5) * G, (z + 0.5) * G)
					if not Geometry2D.point_is_inside_triangle(q, Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z)): continue
					var y := a.y - (nn.x * (q.x - a.x) + nn.z * (q.y - a.z)) / nn.y
					bench[Vector2i(x, z)] = maxf(bench.get(Vector2i(x, z), -9.0), y)
	m.free()

func _watch(n: Node) -> void:
	for sk: Skeleton3D in n.find_children("*", "Skeleton3D", true, false):
		if not sk.skeleton_updated.is_connected(_keep.bind(sk)): sk.skeleton_updated.connect(_keep.bind(sk))

func _keep(sk: Skeleton3D) -> void:
	var a: Array = []
	for i in sk.get_bone_count(): a.append(sk.get_bone_global_pose(i))
	pose[sk.get_instance_id()] = a

## every drawn point of a person, in the world (skinned as the renderer would)
func _body(n: Node3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree(): continue
		var sk: Skeleton3D = mi.get_node_or_null(mi.skeleton) as Skeleton3D
		var skin := mi.skin
		for si in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(si)
			var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			if sk == null or skin == null or arr[Mesh.ARRAY_BONES] == null:
				for v in vs: out.append(mi.global_transform * v)
				continue
			var ps: Array = pose.get(sk.get_instance_id(), [])
			var bn: PackedInt32Array = arr[Mesh.ARRAY_BONES]; var wt: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
			var per := bn.size() / vs.size()
			var ms: Array = []
			for b in skin.get_bind_count():
				var id := skin.get_bind_bone(b)
				if skin.get_bind_name(b) != &"": id = sk.find_bone(skin.get_bind_name(b))
				ms.append(sk.global_transform * ((ps[id] if ps.size() > id else sk.get_bone_global_pose(id)) as Transform3D) * skin.get_bind_pose(b))
			for i in vs.size():
				var p := Vector3.ZERO; var w := 0.0
				for k in per:
					var ww := wt[i * per + k]
					if ww > 0.0: p += (ms[bn[i * per + k]] * vs[i]) * ww; w += ww
				out.append(p / maxf(w, 0.0001))
	return out

func _seated(p: Dictionary, s: Dictionary, k: int) -> void:
	if not p.has("sl"): print("L1083 SEAT %s lost %s %s %s" % [p.species, p.state, p.anim, SL.inst.pops.slice(-2)]); return
	var pr: Dictionary = s.prop; var sl: Dictionary = s.sl
	var bk: float = float(pr.hx) / 0.98
	var o: Vector3 = sl.o
	var low := {}                # cell -> the body's lowest point over it, height over the bench's foot
	var pts := _body(p.node)
	var foot := 9.0; var back := 9.0
	for v in pts:
		var d := v - o
		var x := d.dot(sl.ax) / bk; var z := d.dot(sl.az) / bk; var y := d.y / bk
		foot = minf(foot, v.y)
		if y > 0.55 and y < 0.9 and absf(x) < 0.85: back = minf(back, z - lerpf(-0.24, -0.32, (y - 0.55) / 0.35))
		if y < 0.3 or y > 1.0: continue       # (feet may be under the bench)
		var c := Vector2i(floori(x / G), floori(z / G))
		low[c] = minf(low.get(c, 9.0), y)
	if k == 1:
		var sk: Skeleton3D = p.node.find_children("*", "Skeleton3D", true, false)[0]
		var was = pose.get(sk.get_instance_id()); pose.erase(sk.get_instance_id())
		var f0 := 9.0
		for v in _body(p.node): f0 = minf(f0, v.y)
		if was != null: pose[sk.get_instance_id()] = was
		print("L1083 POS cur %s pos %s active %s same %s pt %.2f children %s ap root %s anim %s" % [p.sl.cur, p.sl.m.position, SL.inst.active.has(p), p.sl.m == p.node.get_child(0), p.sl.pt, p.node.get_children(), p.ap.get_node(p.ap.root_node), p.ap.current_animation])
		print("L1083 WHY model at %.3f wants %.3f over the bench's foot, floor %.3f; lowest point without modifiers %.1f, with %.1f; modifiers %s" % [p.sl.m.global_position.y - o.y, (p.sl.tw as Vector3).y - o.y, float((s.pos as Vector3).y) - o.y, (f0 - o.y) * 100.0, (foot - o.y) * 100.0,
			sk.get_children().filter(func(q): return q is SkeletonModifier3D).map(func(q): return "%s:%s:%s" % [q.name, (q.get_script() as Script).resource_path.get_file() if q.get_script() else "", q.active])])
	var gaps := PackedFloat32Array()
	for c: Vector2i in low:
		if bench.has(c) and bench[c] > 0.42: gaps.append((float(low[c]) - float(bench[c])) * bk)
	gaps.sort()
	var under := 0
	for g in gaps: if g < 0.02: under += 1
	var hit := get_viewport().get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(o + Vector3(0, 0.9, 0) + (sl.az as Vector3) * 0.02 + (sl.ax as Vector3) * float(sl.x), o - Vector3(0, 0.5, 0) + (sl.az as Vector3) * 0.02 + (sl.ax as Vector3) * float(sl.x), 1))
	print("L1083 SEAT %s %s k%d scale %.2f | cells %d closest %.1f cm, 10%% %.1f, half %.1f, on it (under 2 cm) %d | feet over floor %.1f cm | back %.1f cm | %s ph %s bench %s solid top %.2f" % [p.species, p.anim, k, p.node.scale.y, gaps.size(),
		gaps[0] * 100.0 if gaps.size() else 99.0, gaps[gaps.size() / 10] * 100.0 if gaps.size() else 99.0, gaps[gaps.size() / 2] * 100.0 if gaps.size() else 99.0, under, (foot - float((s.pos as Vector3).y)) * 100.0, back * 100.0,
		"near" if p.near else "far", p.sl.ph, (pr.c as Vector3).snapped(Vector3.ONE * 0.1), hit.position.y - o.y if not hit.is_empty() else -1.0])

func _stalls() -> void:
	for n: Node3D in get_tree().get_nodes_in_group("ambient_citizens") + get_tree().get_nodes_in_group("l1006_posts"):
		_watch(n)
	for n: Node3D in get_tree().get_nodes_in_group("ambient_citizens") + get_tree().get_nodes_in_group("l1006_posts"):
		if not n.is_inside_tree() or not n.is_visible_in_tree(): continue
		var foot := 9e9
		var pts := _body(n)
		if pts.is_empty(): continue
		for v in pts: foot = minf(foot, v.y)
		var top := n.global_position + Vector3(0, 0.6, 0)
		var hit := get_viewport().get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(top, top - Vector3(0, 3, 0), 1))
		var w := ""
		if not hit.is_empty(): w = str((hit.collider as Node).get_path()).right(60)
		var ap: AnimationPlayer = n.find_child("AnimationPlayer", true, false)
		print("L1083 STAND %s %s | feet over floor %.1f cm | clip %s | on %s" % [str(n.get_path()).trim_prefix("/root/Main/Level/"), n.global_position.snapped(Vector3.ONE * 0.1), (foot - hit.position.y) * 100.0 if not hit.is_empty() else -999.0, ap.current_animation if ap else "-", w])

## w652's angler on his bucket: how far the lowest part of him over it is from its top
func _angler() -> void:
	var w := get_tree().root.find_child("W652", true, false)
	for n in get_tree().root.find_children("*", "", true, false):
		if n.get_script() != null and String(n.get_script().resource_path).ends_with("w652/w652.gd"): w = n
	Game.player.global_position = Vector3(68, 0.4, 24.4); Game.player.velocity = Vector3.ZERO      # his pier (life_data)
	await _wait(6.0)
	if w == null or not ("people" in w): print("L1083 no w652"); return
	for g in w.l43.groups:
		if String(g.d.k) == "fisher": print("L1083 angler's spot: built %s failed %s, Vesk at %s, kinds known %s" % [g.root != null, g.get("failed", false), Game.player.global_position.snapped(Vector3.ONE * 0.1), w.people.values().map(func(r: Dictionary) -> String: return r.k)])
	for id in w.people:
		var r: Dictionary = w.people[id]
		if r.k != "fisher": continue
		if r.stool == null: print("L1083 ANGLER no bucket"); continue
		Game.player.global_position = (r.n as Node3D).global_position + Vector3(0, 0.3, 4.0); Game.player.velocity = Vector3.ZERO
		await _wait(2.0)
		w._sit(r); r.h = "sit"; r.t = 0.0; r.dur = 40.0; r.w = 1.0; r.cut = false
		await _wait(6.0)
		var box := AABB(); var first := true
		for mi: MeshInstance3D in ([r.stool] + (r.stool as Node).find_children("*", "MeshInstance3D", true, false)).filter(func(x: Node) -> bool: return x is MeshInstance3D):
			var b := mi.global_transform * mi.get_aabb(); box = b if first else box.merge(b); first = false
		var c := box.get_center(); var low := 9e9; var foot := 9e9
		var deep := 0; var all := 0; var mid := Vector3.ZERO      # what of him is under the pier's boards, and where
		for v in _body(r.n):
			foot = minf(foot, v.y); all += 1
			if v.y < (r.n as Node3D).global_position.y - 0.05: deep += 1; mid += (r.n as Node3D).to_local(v)
			if Vector2(v.x - c.x, v.z - c.z).length() < 0.13: low = minf(low, v.y)
		print("L1083 angler: %d of %d points under the boards, middle %s from where he stands" % [deep, all, mid / maxf(deep, 1.0)])
		print("L1083 ANGLER %s %s %s clip %s | over his bucket %.1f cm, feet over the floor %.1f cm, bucket's foot %.1f cm" % [r.it.sp, (r.n as Node3D).global_position.snapped(Vector3.ONE * 0.1), r.sat, r.it.clip, (low - box.end.y) * 100.0, (foot - (r.n as Node3D).global_position.y) * 100.0, (box.position.y - (r.n as Node3D).global_position.y) * 100.0])

## whoever sits or leans has their place in the crowd moved 9 m away, then gets up: how far does the body jump in one frame?
func _shove() -> void:
	Game.player.global_position = Vector3(0, 0.3, 34); Game.player.velocity = Vector3.ZERO
	var seen := {}
	for i in 60 * 120:
		await get_tree().process_frame
		for p in crowd.people:
			if not p.has("sl") or p.sl.ph != "on" or seen.has(p.node): continue
			seen[p.node] = true
			var m: Node3D = p.sl.m; var mode: String = p.sl.mode; var at := m.global_position; var worst := 0.0
			p.pos += Vector3(8, 0, 4); (p.node as Node3D).position = p.pos
			for k in 5: await get_tree().physics_frame
			preload("res://scripts/level/sitlean373/sitlean373.gd").stand(p, true)
			for k in 60:
				var was := m.global_position
				await get_tree().physics_frame
				worst = maxf(worst, was.distance_to(m.global_position))
			print("L1083 SHOVE %s %s: worst step %.2f m a tick, ends %.1f m from the seat" % [p.species, mode, worst, at.distance_to(m.global_position)])
			break
		if seen.size() >= 5: return
