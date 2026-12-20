extends Node
## ground316 probe (`--ground316-probe=<out prefix>`, with --no-title --no-bots --no-cutscenes --no-capture --no-batch, under a
## real renderer: xvfb + gl_compatibility, since multimesh instances read as identity headless).
## Every placed piece that could rest on something (a mesh's prop root, found by climbing parents while the group stays
## prop-sized, or one multimesh instance) gets five down-rays from its base footprint (centre + four corners at 35 %)
## against the drawn scenery (every visible mesh and multimesh instance as two-sided trimesh in a private physics space,
## skipping the piece's own meshes). Per ray: the gap from the piece's base to the first upward-facing surface (negative:
## the surface is above the base, the piece is sunk), or "in" when the ray starts inside something.
## Writes <prefix>.tsv (one row per piece with a finding, plus a summary per area) and quits.
## Env361* / Env396* wall dressing is scenery only, not judged (small490; `--ground316-env` judges it too).
## `--ground316-all` writes every piece, not only findings. `--ground316-fixlog` (with the fix on) is for the after run.
var out := ""
var all := false
var space: RID
var space_big: RID
var st_big: PhysicsDirectSpaceState3D
var obs: Array = []          # [node, mesh, xform, aabb, inst, group]
var cells := {}              # Vector2i -> { body, idx: Array }
var _shape_cache := {}
const CELL := 16.0
const MAX_XZ := 4.5
const MAX_Y := 5.0
var groups := {}             # key -> { root, inst, ab: AABB, n }
var clusters := {}           # cluster key -> { root (biggest piece), inst, ab, n, names }

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ground316-probe="): out = a.get_slice("=", 1)
	all = OS.get_cmdline_user_args().has("--ground316-all")
	_run.call_deferred()

func _wait(n: int) -> bool:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return false
	return true

func _run() -> void:
	if not await _wait(300): return
	Engine.max_fps = 0
	var L: Node = Game.level
	var b = Game.main.get_node_or_null("ZzzBatcher")
	var t := 0
	while b != null and "done" in b and not b.done and t < 4000:
		if not await _wait(10): return
		t += 10
	if not await _wait(30): return
	var t0 := Time.get_ticks_msec()
	# 1. every drawn piece
	var anc_ab := {}; var anc_n := {}
	pickups = _pickup_nodes(L)
	var meshes: Array = []
	for g in L.find_children("*", "GeometryInstance3D", true, false):
		if not (g as Node3D).is_visible_in_tree() or _skip(g): continue
		if g is MeshInstance3D and (g as MeshInstance3D).mesh:
			var mi := g as MeshInstance3D
			var ab := mi.global_transform * mi.mesh.get_aabb()
			meshes.append([mi, ab])
			var p := mi.get_parent()
			for k in 12:
				if p == null or p == L or not (p is Node3D): break
				anc_ab[p] = (anc_ab[p] as AABB).merge(ab) if anc_ab.has(p) else ab
				anc_n[p] = int(anc_n.get(p, 0)) + 1
				p = p.get_parent()
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh and (g as MultiMeshInstance3D).multimesh.mesh:
			var mm := (g as MultiMeshInstance3D).multimesh
			var cnt := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
			for i in cnt:
				var x := (g as Node3D).global_transform * mm.get_instance_transform(i)
				var key := "%d#%d" % [g.get_instance_id(), i]
				if _env(g): _add_obs(g, mm.mesh, x, i, "env:" + key); continue    # small490: scenery, not judged
				_add_obs(g, mm.mesh, x, i, key)
				var ab := x * mm.mesh.get_aabb()
				groups[key] = { root = g, inst = i, ab = ab, n = 1 }
	for e in meshes:
		var mi: MeshInstance3D = e[0]
		if _env(mi): _add_obs(mi, mi.mesh, mi.global_transform, -1, "env:%d" % mi.get_instance_id()); continue   # small490
		var root: Node3D = mi
		var p := mi.get_parent()
		for k in 12:
			if p == null or p == L or not (p is Node3D) or not anc_ab.has(p): break
			var ab: AABB = anc_ab[p]
			if ab.size.x > MAX_XZ or ab.size.z > MAX_XZ or ab.size.y > MAX_Y or int(anc_n[p]) > 60: break
			root = p; p = p.get_parent()
		var key := str(root.get_instance_id())
		_add_obs(mi, mi.mesh, mi.global_transform, -1, key)
		if groups.has(key): groups[key].ab = (groups[key].ab as AABB).merge(e[1]); groups[key].n += 1
		else: groups[key] = { root = root, inst = -1, ab = e[1], n = 1 }
	# pieces that touch (kitbash props spread over one multimesh per material, crate stacks, stall goods on a table)
	# are one cluster: small pieces only, so the floor or a building never joins them
	var keys := groups.keys()
	var parent := {}
	for k in keys: parent[k] = k
	var hash := {}
	for k in keys:
		var ab: AABB = groups[k].ab
		if not _small(ab): continue
		var a0 := (ab.position / 2.0).floor(); var a1 := (ab.end / 2.0).floor()
		for gx in range(int(a0.x), int(a1.x) + 1):
			for gy in range(int(a0.y), int(a1.y) + 1):
				for gz in range(int(a0.z), int(a1.z) + 1): (hash.get_or_add(Vector3i(gx, gy, gz), []) as Array).append(k)
	for cell in hash:
		var ks: Array = hash[cell]
		if ks.size() > 300: continue
		for i in ks.size():
			var abi: AABB = (groups[ks[i]].ab as AABB).grow(0.01)
			for j in range(i + 1, ks.size()):
				if abi.intersects(groups[ks[j]].ab): _union(parent, ks[i], ks[j])
	for k in keys:
		var r = _find(parent, k)
		var g: Dictionary = groups[k]
		var c: Dictionary = clusters.get_or_add(r, { root = g.root, inst = g.inst, ab = g.ab, n = 0, names = {}, vol = -1.0 })
		c.ab = (c.ab as AABB).merge(g.ab); c.n += g.n
		(c.names as Dictionary)[_path(g.root).get_slice("/", 0) + "/" + _path(g.root).get_slice("/", 1)] = true
		var v := (g.ab as AABB).size.x * (g.ab as AABB).size.z + (g.ab as AABB).size.y * 0.01
		if v > c.vol: c.root = g.root; c.inst = g.inst; c.vol = v
	for o in obs: if parent.has(o[5]): o[5] = _find(parent, o[5])
	print("[ground316] %d obstacles, %d pieces, %d clusters, %d cells (%d ms)" % [obs.size(), groups.size(), clusters.size(), cells.size(), Time.get_ticks_msec() - t0])
	get_viewport().disable_3d = true
	var pl: Node3D = Game.player
	if pl: pl.set_physics_process(false); pl.set_process(false)
	# 2. physics: one body per 16 m column
	# a second space holds only the scenery no judged piece belongs to (floors, decks, buildings): a ray there needs no
	# own-piece skipping, so a floor exactly flush with a piece's bottom face is still met
	var judged := {}
	for key in clusters:
		var ab: AABB = clusters[key].ab
		if ab.size.x <= 6.0 and ab.size.z <= 6.0 and ab.size.y <= MAX_Y: judged[key] = true
	space = PhysicsServer3D.space_create(); PhysicsServer3D.space_set_active(space, true)
	space_big = PhysicsServer3D.space_create(); PhysicsServer3D.space_set_active(space_big, true)
	var bodies := {}
	for c in cells:
		for big in [false, true]:
			var body := PhysicsServer3D.body_create()
			PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
			PhysicsServer3D.body_set_space(body, space_big if big else space)
			var idx: Array = []
			for i in cells[c]:
				if big and judged.has(obs[i][5]): continue
				var sh := _shape(obs[i][1])
				if sh == null: continue
				PhysicsServer3D.body_add_shape(body, sh.get_rid(), obs[i][2]); idx.append(i)
			bodies[body] = idx
	if not await _wait(3): return
	print("[ground316] physics up (%d ms)" % (Time.get_ticks_msec() - t0))
	var st := PhysicsServer3D.space_get_direct_state(space)
	st_big = PhysicsServer3D.space_get_direct_state(space_big)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ground316-under="):   # debug: gap under every flat (PlaneMesh) instance of nodes named <prefix>*
			var pre := a.get_slice("=", 1); var hist := {}; var nn := 0
			for i in obs.size():
				var o: Array = obs[i]
				if not (o[1] is PlaneMesh) or not String((o[0] as Node).name).begins_with(pre): continue
				var x: Transform3D = o[2]
				var q := PhysicsRayQueryParameters3D.new(); q.hit_back_faces = true
				q.from = x.origin + Vector3(0, 0.001, 0); q.to = x.origin - Vector3(0, 2.0, 0)
				var gap = null
				for kk in 16:
					var hh := st.intersect_ray(q)
					if hh.is_empty(): break
					var idx: Array = bodies.get(hh.rid, [])
					var oi: int = idx[hh.shape] if hh.shape >= 0 and hh.shape < idx.size() else -1
					if oi >= 0 and not (obs[oi][1] is PlaneMesh) and (hh.normal as Vector3).y > 0.3: gap = x.origin.y - (hh.position as Vector3).y; break
					q.from = (hh.position as Vector3) - Vector3(0, 0.0002, 0)
				var k := "none" if gap == null else "%.2f" % snappedf(float(gap), 0.01)
				hist[k] = int(hist.get(k, 0)) + 1; nn += 1
			var ks := hist.keys(); ks.sort()
			print("[ground316 under] %s: %d flats; gap histogram %s" % [pre, nn, str(ks.map(func(k): return "%s:%d" % [k, hist[k]]))])
		if a.begins_with("--ground316-who="):   # debug: every drawn thing whose box holds the point
			var v := a.get_slice("=", 1).split(","); var p := Vector3(float(v[0]), float(v[1]), float(v[2]))
			for g in L.find_children("*", "GeometryInstance3D", true, false):
				var ab := (g as GeometryInstance3D).global_transform * (g as GeometryInstance3D).get_aabb()
				if ab.grow(0.05).has_point(p): print("[ground316 who] %s %s vis=%s skip=%s ab=%s" % [g.get_class(), _desc(g), (g as Node3D).is_visible_in_tree(), _skip(g), ab])
		if a.begins_with("--ground316-ray="):   # debug: every surface down a vertical line
			for xyz in a.get_slice("=", 1).split(";"):
				var v := xyz.split(","); var p := Vector3(float(v[0]), float(v[1]), float(v[2]))
				var q := PhysicsRayQueryParameters3D.new(); q.hit_back_faces = true; q.from = p + Vector3(0, 2, 0); q.to = p - Vector3(0, 3, 0)
				for k in 12:
					var hh := st.intersect_ray(q)
					if hh.is_empty(): break
					var idx: Array = bodies.get(hh.rid, [])
					var oi: int = idx[hh.shape] if hh.shape >= 0 and hh.shape < idx.size() else -1
					print("[ground316 ray] %s y=%.3f n=%s %s" % [xyz, (hh.position as Vector3).y, str(hh.normal), _desc(obs[oi][0]) if oi >= 0 else "?"])
					q.from = (hh.position as Vector3) - Vector3(0, 0.0002, 0)
	# 3. rays
	var rows: Array = []
	var per := {}
	var n := 0
	var big := 0
	for key in clusters:
		var g: Dictionary = clusters[key]
		var ab: AABB = g.ab
		if ab.size.x > 6.0 or ab.size.z > 6.0 or ab.size.y > MAX_Y: big += 1; continue
		if ab.size.y < 0.06: continue
		if ab.size.x < 0.06 and ab.size.z < 0.06: continue
		n += 1
		var base := ab.position.y
		var h := ab.size.y
		var c := ab.get_center()
		var hx := ab.size.x * 0.35; var hz := ab.size.z * 0.35
		var gaps: Array = []
		for o in [Vector2.ZERO, Vector2(hx, hz), Vector2(-hx, hz), Vector2(hx, -hz), Vector2(-hx, -hz)]:
			gaps.append(_down(st, bodies, key, Vector3(c.x + o.x, base, c.z + o.y), minf(h * 0.5, 0.6)))
		var res := _classify(gaps)
		var nm := " ".join((g.names as Dictionary).keys())
		var plant := nm.contains("Leaf") or nm.contains("Clump") or nm.contains("Grass") or nm.contains("Bush") or nm.contains("Plant") or nm.contains("Hedge") or nm.contains("Flower") or nm.contains("Vine") or nm.contains("Ivy")
		if res.kind == "sink" and (plant or nm.contains("Spread_junk/Scrap_")): res = { kind = "", amt = 0.0 }   # by design: soil, junk heap
		if res.kind == "sink" and maxf(ab.size.x, ab.size.z) < 0.3 * ab.size.y: res = { kind = "", amt = 0.0 }   # posts and poles are set into what they stand in
		if res.kind == "float" and _side_touch(st, bodies, key, ab): res = { kind = "", amt = 0.0 }   # held by what it leans on
		var ar: String = Snd.director._locate(c) if Snd.director else "?"
		var pa: Dictionary = per.get_or_add(ar, { pieces = 0, float = 0, sink = 0, edge = 0 })
		pa.pieces += 1
		if res.kind != "": pa[res.kind] += 1
		if res.kind != "" or all:
			rows.append([res.kind, "%.3f" % res.amt, ar, _desc(g.root) + ("#%d" % g.inst if g.inst >= 0 else "") + (" +" + nm if g.n > 1 else ""), g.n,
				"%.2f,%.2f,%.2f" % [c.x, base, c.z], "%.2f,%.2f,%.2f" % [ab.size.x, ab.size.y, ab.size.z],
				" ".join(gaps.map(func(v): return "-" if v == null else ("in" if v is String else "%.3f" % v))),
				_rootpos(g.root, g.inst)])
	print("[ground316] %d clusters too big to judge" % big)
	_write(rows, per, n)
	get_tree().quit()

## first upward-facing non-own surface under p, from `lift` above it: gap (base - surface), "in" if the ray starts inside
## something, null when nothing within 2 m
func _down(st: PhysicsDirectSpaceState3D, bodies: Dictionary, key: String, p: Vector3, lift: float):
	var q := PhysicsRayQueryParameters3D.new(); q.hit_back_faces = true
	var from := p + Vector3(0, lift, 0)
	var big_y := -INF
	q.from = from; q.to = p + Vector3(0, -2.0, 0)
	for k in 6:
		var hb := st_big.intersect_ray(q)
		if hb.is_empty(): break
		if (hb.normal as Vector3).y > 0.3: big_y = (hb.position as Vector3).y; break
		q.from = (hb.position as Vector3) + Vector3(0, -0.0002, 0)
	for k in 12:
		q.from = from; q.to = p + Vector3(0, -2.0, 0)
		var hh := st.intersect_ray(q)
		if hh.is_empty(): return null if big_y == -INF else p.y - big_y
		var hp: Vector3 = hh.position
		var idx: Array = bodies.get(hh.rid, [])
		var oi: int = idx[hh.shape] if hh.shape >= 0 and hh.shape < idx.size() else -1
		var own: bool = oi >= 0 and obs[oi][5] == key
		var ny: float = (hh.normal as Vector3).y
		if not own:
			if ny > 0.3: return p.y - maxf(hp.y, big_y)
		elif absf(hp.y - p.y) < 0.003 and _flush(st, bodies, key, p):
			return p.y - maxf(p.y, big_y)   # a surface flush with the piece's own bottom (a ray can't tell the two apart)
		from = hp + Vector3(0, -0.0002, 0)
	return null if big_y == -INF else p.y - big_y

var _thin := BoxShape3D.new()
func _flush(st: PhysicsDirectSpaceState3D, bodies: Dictionary, key: String, p: Vector3) -> bool:
	_thin.size = Vector3(0.02, 0.005, 0.02)
	var q := PhysicsShapeQueryParameters3D.new(); q.shape = _thin; q.transform = Transform3D(Basis.IDENTITY, p + Vector3(0, -0.002, 0))
	for h in st.intersect_shape(q, 16):
		var idx: Array = bodies.get(h.rid, [])
		var oi: int = idx[h.shape] if h.shape >= 0 and h.shape < idx.size() else -1
		if oi >= 0 and obs[oi][5] != key: return true
	return false

func _small(ab: AABB) -> bool:
	return ab.size.x <= MAX_XZ and ab.size.z <= MAX_XZ and ab.size.y <= MAX_Y

func _find(par: Dictionary, k):
	while par[k] != k:
		par[k] = par[par[k]]; k = par[k]
	return k

func _union(par: Dictionary, a, b) -> void:
	var ra = _find(par, a); var rb = _find(par, b)
	if ra != rb: par[ra] = rb

## something non-own right beside it at mid-height (a wall, a post, a beam it is fixed to)
func _side_touch(st: PhysicsDirectSpaceState3D, bodies: Dictionary, key: String, ab: AABB) -> bool:
	var c := ab.get_center()
	var q := PhysicsRayQueryParameters3D.new(); q.hit_back_faces = true
	for y in [ab.position.y + ab.size.y * 0.2, c.y, ab.end.y - ab.size.y * 0.1]:
		for d in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1), Vector3(0, 1, 0)]:
			var reach := (ab.size.x * 0.5 if d.x != 0 else (ab.size.z * 0.5 if d.z != 0 else ab.size.y * 0.5)) + 0.04
			var from := Vector3(c.x, y, c.z)
			for k in 10:
				q.from = from; q.to = Vector3(c.x, y, c.z) + d * reach
				var hh := st.intersect_ray(q)
				if hh.is_empty(): break
				var idx: Array = bodies.get(hh.rid, [])
				var oi: int = idx[hh.shape] if hh.shape >= 0 and hh.shape < idx.size() else -1
				if oi >= 0 and obs[oi][5] != key: return true
				from = (hh.position as Vector3) + d * 0.003
	return false

func _classify(gaps: Array) -> Dictionary:
	var nums: Array = gaps.filter(func(v): return v != null and not (v is String))
	var ins := gaps.filter(func(v): return v is String).size()
	var c = gaps[0]
	if ins >= 3: return { kind = "sink", amt = 0.6 }
	if nums.size() + ins == 0: return { kind = "", amt = 0.0 }   # nothing under it within 2 m: hung or mounted, by design
	var lo: float = nums.min() if nums.size() > 0 else 0.0
	var sup := nums.filter(func(v): return v <= 0.02 and v >= -0.05).size()
	# resting on nothing: the centre has no support near, but a corner does (over an edge or a gap)
	if (c == null or (c is float and c > 0.3)) and sup >= 1: return { kind = "edge", amt = 0.0 if c == null else c }
	if sup > 0: return { kind = "", amt = 0.0 }
	if nums.size() >= 3 and lo > 0.02 and lo <= 0.6: return { kind = "float", amt = lo }
	var neg := nums.filter(func(v): return v < -0.05)
	if neg.size() + ins >= 3:
		neg.sort()
		return { kind = "sink", amt = -float(neg[neg.size() / 2]) if neg.size() > 0 else 0.6 }
	return { kind = "", amt = 0.0 }

func _add_obs(n: Node, m: Mesh, x: Transform3D, inst: int, key: String) -> void:
	var ab := x * m.get_aabb()
	if ab.size.length() > 400.0 or ab.size.length() < 0.02: return   # (the far backdrop would spread over thousands of cells: Jolt caps bodies at 10240)
	var i := obs.size()
	obs.append([n, m, x, ab, inst, key])
	var a := (Vector2(ab.position.x, ab.position.z) / CELL).floor(); var b := (Vector2(ab.end.x, ab.end.z) / CELL).floor()
	for gx in range(int(a.x), int(b.x) + 1):
		for gz in range(int(a.y), int(b.y) + 1): (cells.get_or_add(Vector2i(gx, gz), []) as Array).append(i)

func _shape(m: Mesh) -> ConcavePolygonShape3D:
	if _shape_cache.has(m): return _shape_cache[m]
	var s: ConcavePolygonShape3D = null
	if m.get_faces().size() >= 3:
		s = ConcavePolygonShape3D.new(); s.set_faces(m.get_faces()); s.backface_collision = true
	_shape_cache[m] = s
	return s

var pickups := {}
## pickups float and spin by design (place310 checks those)
func _pickup_nodes(L: Node) -> Dictionary:
	var d := {}
	var col: Node = Game.main.get_node_or_null("Collectibles")
	if col and "items" in col:
		for it in col.items:
			if is_instance_valid(it.node): d[it.node] = true
	for hn in ["DocksAnim", "MastFX", "TerraceLife", "GardenLife"]:
		var h: Node = L.find_child(hn, true, false)
		if h == null or not ("sprockets" in h): continue
		for sp in h.sprockets:
			var nd = sp.get("node", sp.get("n"))
			if nd is Node and is_instance_valid(nd): d[nd] = true
	return d

## small490 (health487 issue 9): env361 / env396 wall dressing (brackets, sills, awnings of about 0.12 m, put on a
## wall face by their own checks, nothing more than 0.45 m off it) is not judged: it stays in as scenery that other
## pieces may rest on, but is no piece of its own and joins no cluster. `--ground316-env` judges it as before.
var _env_on := not OS.get_cmdline_user_args().has("--ground316-env")
func _env(n: Node) -> bool:
	if not _env_on: return false
	var p := n
	for i in 16:
		if p == null or p == Game.level: return false
		var nm := String(p.name)
		if nm.begins_with("Env361") or nm.begins_with("Env396"): return true
		p = p.get_parent()
	return false

func _skip(n: Node) -> bool:
	if n is GPUParticles3D or n is CPUParticles3D or n is Label3D or n is Decal: return true
	if n is GeometryInstance3D and (n as GeometryInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and n is MeshInstance3D:
		var m = (n as MeshInstance3D).get_active_material(0)
		if m is StandardMaterial3D and ((m as StandardMaterial3D).transparency != 0 or (m as StandardMaterial3D).shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED): return true   # glows, shafts, sprites
	var p := n
	for i in 16:
		if p == null or p == Game.level: return false
		if p is CharacterBody3D or p is RigidBody3D or p is Skeleton3D or pickups.has(p): return true
		var nm := String(p.name)
		if nm.begins_with("Crowd") or nm.contains("Citizen") or nm.contains("SkyWorld") or nm.contains("Wayfind") or nm.contains("Ping") or nm.contains("Collectibles"): return true
		p = p.get_parent()
	return false

func _rootpos(n, inst: int) -> String:
	if not is_instance_valid(n): return ""
	var x: Transform3D = (n as Node3D).global_transform
	if inst >= 0: x = x * (n as MultiMeshInstance3D).multimesh.get_instance_transform(inst)
	return "%.3f,%.3f,%.3f" % [x.origin.x, x.origin.y, x.origin.z]

func _desc(n) -> String:
	if not is_instance_valid(n): return "(freed)"
	var m: Mesh = (n as MeshInstance3D).mesh if n is MeshInstance3D else ((n as MultiMeshInstance3D).multimesh.mesh if n is MultiMeshInstance3D else null)
	if m == null:
		for c in (n as Node).find_children("*", "MeshInstance3D", true, false):
			m = (c as MeshInstance3D).mesh; break
	var mt := (m.resource_path.get_file() + "::" if m and m.resource_path != "" else "") + (m.get_class() if m else "?")
	if m is PrimitiveMesh: mt += " " + str((m.get_aabb().size * 10).round() / 10)
	return "%s [%s]" % [_path(n), mt]

func _path(n) -> String:
	var p: Node = n; var s := ""
	for i in 4:
		if p == null or p == Game.level: break
		s = String(p.name) + ("/" + s if s != "" else ""); p = p.get_parent()
	return s

func _write(rows: Array, per: Dictionary, n: int) -> void:
	var f := FileAccess.open(out + ".tsv", FileAccess.WRITE)
	f.store_line("kind\tamount_m\tarea\tpiece\tmeshes\tbase_centre\tsize\tgaps(c,++,-+,+-,--)\troot_pos")
	for r in rows: f.store_line("\t".join(r.map(func(v): return str(v))))
	f.close()
	var g := FileAccess.open(out + "_areas.tsv", FileAccess.WRITE)
	g.store_line("area\tpieces\tfloat\tsink\tedge")
	for a in per: g.store_line("%s\t%d\t%d\t%d\t%d" % [a, per[a].pieces, per[a].float, per[a].sink, per[a].edge])
	g.close()
	print("[ground316] %d pieces checked, %d findings -> %s.tsv" % [n, rows.size(), out])
