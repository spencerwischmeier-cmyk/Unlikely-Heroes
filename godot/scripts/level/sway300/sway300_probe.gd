extends Node
## sway300 probe (`--sway300-probe=<out prefix>`, with --no-title --no-bots --no-cutscenes --no-capture): does anything that
## moves on its own pass through the scenery at the extremes of its motion?
##   1. Shader sways (wind225's families: life144 cloth/plants/bunting/pennants/nets, life147 lamps/tarps/flutter, leaf
##      clumps, grass, gardens foliage, terrace cloth, route pennants/banners, mast flags): each family's vertex maths is
##      evaluated here on the CPU, per vertex, over `--sway300-secs` (default 60) of game time in 0.25 s steps, in a strong
##      gust (snd148's wind_gust 1, the mast flags' gust 1; wind225's rolling bands as they are).
##   2. Script / animation movers (cranes, ships, lifts, fans, trolleys, hanging signs...): every MeshInstance3D's global
##      transform is sampled while Vesk is taken round the level's debug spots (`--sway300-tour=<s per spot>`, default 12).
## Each moving piece's vertices are then swept against the static scenery around it (every other visible mesh and
## multimesh instance at rest, as trimesh shapes in a private physics space, both faces): a vertex that crosses a surface
## passes through it. Plants against plants are not counted (leaves brushing leaves is what leaves do).
## Writes <prefix>.tsv (one row per piece that moves: kind, family, path, area, max sway, max penetration, share of the
## time it is through, what it goes into, where) and <prefix>_unported.txt (moving shaders it cannot evaluate). Then quits.
## `--sway300-only=<substring>` limits to pieces whose path contains it; `--no-sway300` (the fix off) for the before run.
const W225 := preload("res://scripts/level/wind225/wind225.gd")
const STEP := 0.25
const MAXV := 36          # vertices per piece swept
const MAXI := 300         # instances per multimesh swept
const PEN := 0.02         # deeper than this counts as through

var out := ""
var secs := 60.0
var tour_s := 12.0
var fine_s := 6.0
var only := ""
var part := ""            # "script" (headless is fine: no multimesh reads) or "shader" (needs a real renderer); "" both
var space: RID
var rows: Array = []
var unported := {}
var _shape_cache := {}    # Mesh -> ConcavePolygonShape3D
var _arr_cache := {}      # [mesh, surface] -> arrays

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sway300-probe="): out = a.get_slice("=", 1)
		if a.begins_with("--sway300-secs="): secs = float(a.get_slice("=", 1))
		if a.begins_with("--sway300-tour="): tour_s = float(a.get_slice("=", 1))
		if a.begins_with("--sway300-only="): only = a.get_slice("=", 1)
		if a.begins_with("--sway300-part="): part = a.get_slice("=", 1)
		if a.begins_with("--sway300-fine="): fine_s = float(a.get_slice("=", 1))   # sway301: a full machinery cycle per spot
	_run.call_deferred()

func _wait(n: int) -> bool:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return false
	return true

func _run() -> void:
	if not await _wait(200): return
	var L: Node = Game.level
	var fix: Node = L.get_node_or_null("Sway300")
	while fix and is_instance_valid(fix) and fix.is_physics_processing():   # its material copies first
		if not await _wait(10): return
	if fix: print("[sway300] fix on: %d pieces damped" % fix.fixed.size())
	# --- every visible mesh / multimesh: obstacles, shader movers, and a pose baseline for script movers
	var meshes: Array = []        # MeshInstance3D
	var mms: Array = []           # MultiMeshInstance3D
	for g in L.find_children("*", "GeometryInstance3D", true, false):
		if not is_instance_valid(g) or not (g as Node3D).is_visible_in_tree() or _skip_node(g): continue
		if g is MeshInstance3D and (g as MeshInstance3D).mesh: meshes.append(g)
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh and (g as MultiMeshInstance3D).multimesh.mesh: mms.append(g)
	print("[sway300] meshes %d multimeshes %d" % [meshes.size(), mms.size()])
	# --- script movers: tour the level, sampling poses
	var base := {}
	for m in meshes: base[m] = (m as Node3D).global_transform
	var poses := {}               # node -> [Transform3D...] (sampled while it moves)
	var spots: Array = []
	for k in L.debug_spots:
		var p: Vector3 = L.debug_spots[k][0]
		var near := false
		for q in spots: if (q as Vector3).distance_to(p) < 25.0: near = true; break
		if not near: spots.append(p)
	var pl: Node3D = Game.main.player if Game.main else null
	var steps := int(tour_s / 0.5) if part != "shader" else 0
	var si := 0
	for sp in spots:
		si += 1
		if steps > 0: print("[sway300] tour spot %d / %d" % [si, spots.size()])
		if pl: pl.global_position = sp + Vector3(0, 0.2, 0); pl.set("velocity", Vector3.ZERO)
		for i in steps:
			if not await _wait(int(Engine.physics_ticks_per_second * 0.5)): return
			for m in meshes:
				if not is_instance_valid(m): continue
				var x: Transform3D = (m as Node3D).global_transform
				var b: Transform3D = base[m]
				if x.origin.distance_squared_to(b.origin) > 0.0001 or (not x.basis.is_equal_approx(b.basis) and _corner_move(m, x, b) > 0.01):
					if not poses.has(m): poses[m] = [b]
					var arr: Array = poses[m]
					if arr.size() < 400: arr.append(x)
	print("[sway300] tour %d spots; %d meshes moved" % [spots.size(), poses.size()])
	var mf := FileAccess.open(out + "_moved.txt", FileAccess.WRITE)
	for m in poses:
		if not is_instance_valid(m): continue
		var ps: Array = poses[m]
		var d := 0.0
		for x in ps: d = maxf(d, _corner_move(m, x, ps[0]))
		mf.store_line("%.2f\t%d\t%s" % [d, ps.size(), _path(m)])
	mf.close()
	# fine pass: what moved is recorded every 2 physics ticks (short steps, so a turning piece's path is followed, not cut
	# across) while Vesk stands at each spot again
	if steps > 0:
		var movers: Array = poses.keys().filter(func(m): return is_instance_valid(m))
		var fine := {}
		for m in movers: fine[m] = [base[m]]
		si = 0
		for sp in spots:
			si += 1
			print("[sway300] fine spot %d / %d" % [si, spots.size()])
			if pl: pl.global_position = sp + Vector3(0, 0.2, 0); pl.set("velocity", Vector3.ZERO)
			if not await _wait(int(Engine.physics_ticks_per_second * 1.0)): return
			for i in int(fine_s * Engine.physics_ticks_per_second / 2):
				if not await _wait(2): return
				for m in movers:
					if not is_instance_valid(m): continue
					var arr: Array = fine[m]
					if arr.size() >= 900: continue
					var x: Transform3D = (m as Node3D).global_transform
					var last: Transform3D = arr[arr.size() - 1]
					if x.origin.distance_squared_to(last.origin) > 1e-6 or not x.basis.is_equal_approx(last.basis): arr.append(x)
		for m in movers: poses[m] = fine[m]
	# --- obstacle index (AABBs in a 6 m grid)
	var obs: Array = []           # [node, mesh, xform, aabb, plant]
	for m in meshes:
		if not is_instance_valid(m): continue
		var mi := m as MeshInstance3D
		if mi.mesh == null: continue
		if poses.has(m): continue      # moving machinery is not an obstacle at a frozen pose (its own parts move with it)
		var x: Transform3D = base[m]
		var ab: AABB = x * mi.mesh.get_aabb()
		if ab.size.length() > 250.0 or ab.size.length() < 0.05: continue
		obs.append([mi, mi.mesh, x, ab, _plant(mi)])
	for g in mms:
		var mmi := g as MultiMeshInstance3D
		var mm := mmi.multimesh
		var plant := _plant(mmi)
		if plant: continue     # leaves and grass are not obstacles
		var gx := mmi.global_transform
		for i in mm.instance_count:
			var x := gx * mm.get_instance_transform(i)
			var ab: AABB = x * mm.mesh.get_aabb()
			if ab.size.length() > 250.0 or ab.size.length() < 0.05: continue
			obs.append([mmi, mm.mesh, x, ab, false, i])
	var grid := {}
	for i in obs.size():
		var ab: AABB = obs[i][3]
		for c in _cells(ab): (grid.get_or_add(c, []) as Array).append(i)
	print("[sway300] obstacles %d" % obs.size())
	space = PhysicsServer3D.space_create()
	PhysicsServer3D.space_set_active(space, true)
	# --- pieces to sweep
	var travellers := 0
	var pieces: Array = []        # {node, inst, kind, fam, paths: per vertex [rest, [poses...]]}
	for m in meshes:
		if not is_instance_valid(m): continue
		if only != "" and not str(m.get_path()).contains(only): continue
		if (m as MeshInstance3D).mesh == null: continue
		if poses.has(m) and part != "shader":
			# a traveller (critter, drone, vehicle, lift car, gondola) goes places rather than swinging about one: not dressing
			var ps: Array = poses[m]
			var trav := 0.0
			for x in ps: trav = maxf(trav, ((x as Transform3D).origin - (ps[0] as Transform3D).origin).length())
			if trav > 4.0: travellers += 1
			else: pieces.append({ node = m, inst = -1, kind = "script", fam = _anim_kind(m), poses = ps })
		var mi := m as MeshInstance3D
		if part == "script": continue
		for s in mi.mesh.get_surface_count():
			var mat: Material = mi.get_surface_override_material(s)
			if mat == null: mat = mi.material_override
			if mat == null: mat = mi.mesh.surface_get_material(s)
			var fam := _family(mat)
			if fam == "": continue
			pieces.append({ node = m, inst = -1, kind = "shader", fam = fam, mat = mat, surf = s, mesh = mi.mesh, x = base[m], plant = _plant(mi) })
	for g in mms:
		if part == "script": break
		var mmi := g as MultiMeshInstance3D
		if only != "" and not str(mmi.get_path()).contains(only): continue
		var mm := mmi.multimesh
		for s in mm.mesh.get_surface_count():
			var mat: Material = mmi.material_override if mmi.material_override else mm.mesh.surface_get_material(s)
			var fam := _family(mat)
			if fam == "": continue
			var idx: Array = range(mm.instance_count)
			if idx.size() > MAXI:
				var rng := RandomNumberGenerator.new(); rng.seed = 300
				for i in range(idx.size() - 1, 0, -1):
					var j := rng.randi_range(0, i); var t = idx[i]; idx[i] = idx[j]; idx[j] = t
				idx = idx.slice(0, MAXI)
			for i in idx:
				pieces.append({ node = mmi, inst = i, kind = "shader", fam = fam, mat = mat, surf = s, mesh = mm.mesh, x = mmi.global_transform * mm.get_instance_transform(i), of = mm.instance_count, plant = _plant(mmi) })
	print("[sway300] pieces %d (travellers left out: %d)" % [pieces.size(), travellers])
	# --- each piece's vertex tracks, then sweep them region by region (one obstacle body per 12 m region)
	var groups := {}
	var n := 0
	for pc in pieces:
		n += 1
		if n % 500 == 0:
			print("[sway300] tracks %d / %d" % [n, pieces.size()])
			if not await _wait(1): return
		var tracks := _tracks(pc)
		if tracks.is_empty(): continue
		var sweep := AABB(tracks[0][0], Vector3.ZERO)
		var maxd := 0.0
		for tr in tracks:
			for p in tr[1]:
				sweep = sweep.expand(p); maxd = maxf(maxd, (p - tr[0]).length())
		if maxd < 0.005: continue
		pc.tracks = tracks; pc.sweep = sweep; pc.maxd = maxd
		var key := Vector3i((sweep.get_center() / 12.0).floor())
		(groups.get_or_add(key, []) as Array).append(pc)
	print("[sway300] %d regions" % groups.size())
	var gi := 0
	for key in groups:
		gi += 1
		if gi % 25 == 0: print("[sway300] region %d / %d" % [gi, groups.size()])
		var grp: Array = groups[key]
		var cand := {}
		for pc in grp:
			for c in _cells((pc.sweep as AABB).grow(0.05)):
				for i in grid.get(c, []):
					if (obs[i][3] as AABB).grow(0.05).intersects(pc.sweep): cand[i] = true
		var body := PhysicsServer3D.body_create()
		PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
		PhysicsServer3D.body_set_space(body, space)
		PhysicsServer3D.body_set_collision_layer(body, 1)
		var idmap: Array = []
		for i in cand:
			var sh := _shape(obs[i][1])
			if sh == null: continue
			PhysicsServer3D.body_add_shape(body, sh.get_rid(), obs[i][2])
			idmap.append(i)
		if not await _wait(2): return
		for pc in grp:
			var r := { pen = 0.0, share = 0.0, into = "", at = Vector3.ZERO }
			if not idmap.is_empty(): r = _sweep(pc, idmap, obs)
			var tracks: Array = pc.tracks
			var ar: String = Snd.director._locate(tracks[0][0]) if Snd.director else "?"
			rows.append([pc.kind, pc.fam, _path(pc.node) + ("#%d" % pc.inst if pc.inst >= 0 else "") + " [" + _desc(pc.node) + "]", ar, pc.maxd, r.pen, r.share, r.into, r.at, int(pc.get("of", 1))])
		PhysicsServer3D.free_rid(body)
	_write()
	PhysicsServer3D.free_rid(space)
	get_tree().quit()

func _corner_move(m: MeshInstance3D, x: Transform3D, b: Transform3D) -> float:
	if m.mesh == null: return 0.0
	var ab := m.mesh.get_aabb()
	var d := 0.0
	for i in 8: d = maxf(d, (x * ab.get_endpoint(i) - b * ab.get_endpoint(i)).length())
	return d

## ---------------------------------------------------------------- sweeping
func _sweep(pc: Dictionary, idmap: Array, obs: Array) -> Dictionary:
	var st := PhysicsServer3D.space_get_direct_state(space)
	var q := PhysicsRayQueryParameters3D.new()
	q.hit_back_faces = true; q.hit_from_inside = false; q.collision_mask = 1
	var plant_piece: bool = pc.fam in ["leaf_clump", "grass_tuft", "garden_foliage"] or pc.get("plant", false)
	var best := 0.0; var into := ""; var at := Vector3.ZERO
	var through := 0; var total := 0
	if pc.kind == "script": return _sweep_path(pc, st, q, idmap, obs)
	for tr in pc.tracks:
		var rest: Vector3 = tr[0]
		var ps = tr[1]
		var far := _far_poses(rest, ps)
		var hitd := INF; var hdir := Vector3.ZERO
		for p in far:
			var d: Vector3 = p - rest
			var L := d.length()
			if L < 0.005: continue
			var dirv := d / L
			var from := rest
			var walked := 0.0
			for hop in 6:     # step past the piece itself (and past plants, for a plant)
				q.from = from; q.to = p
				var h := st.intersect_ray(q)
				if h.is_empty(): break
				var si: int = h.get("shape", -1)
				var o: Array = obs[idmap[si]] if si >= 0 and si < idmap.size() else []
				var dh := rest.distance_to(h.position)
				var own: bool = not o.is_empty() and o[0] == pc.node and (o.size() < 6 or o[5] == pc.inst)
				if own or (plant_piece and not o.is_empty() and o[4]):
					from = h.position + dirv * 0.002
					if rest.distance_to(from) >= L: break
					continue
				var pen := L - dh
				if pen > best:
					best = pen; at = h.position
					into = (_path(o[0]) + " [" + _desc(o[0]) + "]") if not o.is_empty() else "?"
				if dh < hitd: hitd = dh; hdir = dirv
				break
		total += ps.size()
		if hitd < INF:
			for p in ps:
				if (p - rest).dot(hdir) > hitd + PEN: through += 1
	return { pen = best, share = float(through) / maxf(1.0, total), into = into, at = at }

## a piece moved by a script: follow each vertex along its recorded path (short steps); entering a surface starts a
## pass-through that lasts until the path comes back out of it; depth = how far it got from where it went in
func _sweep_path(pc: Dictionary, st: PhysicsDirectSpaceState3D, q: PhysicsRayQueryParameters3D, idmap: Array, obs: Array) -> Dictionary:
	var best := 0.0; var into := ""; var at := Vector3.ZERO
	var through := 0; var total := 0
	for tr in pc.tracks:
		var ps = tr[1]
		var inside := false; var entry := Vector3.ZERO; var entry_o := ""
		for i in range(1, ps.size()):
			var a: Vector3 = ps[i - 1]; var b: Vector3 = ps[i]
			total += 1
			if a.distance_to(b) > 1e-4:
				q.from = a; q.to = b
				var h := st.intersect_ray(q)
				var guard := 0
				while not h.is_empty() and guard < 4:
					guard += 1
					var si: int = h.get("shape", -1)
					var o: Array = obs[idmap[si]] if si >= 0 and si < idmap.size() else []
					# going in against a face's outward side starts a pass-through, coming out ends it (a piece that sits
					# inside something at rest and moves out of it is not counted)
					var entering := (b - a).dot(h.normal) < 0.0
					if not entering: inside = false
					elif not inside:
						inside = true; entry = h.position
						entry_o = (_path(o[0]) + " [" + _desc(o[0]) + "]") if not o.is_empty() else "?"
					q.from = (h.position as Vector3) + (b - a).normalized() * 0.002
					if q.from.distance_to(a) >= a.distance_to(b): break
					h = st.intersect_ray(q)
			if inside:
				through += 1
				var d := b.distance_to(entry)
				if d > best: best = d; into = entry_o; at = entry
	return { pen = best, share = float(through) / maxf(1.0, total), into = into, at = at }

func _far_poses(rest: Vector3, ps: Array) -> Array:
	# the overall farthest, plus the farthest along +-x, +-y, +-z
	var best := {}
	for p in ps:
		var d: Vector3 = p - rest
		var k := ["m", "x" if d.x > 0 else "-x", "y" if d.y > 0 else "-y", "z" if d.z > 0 else "-z"]
		var v := [d.length(), absf(d.x), absf(d.y), absf(d.z)]
		for i in 4:
			if not best.has(k[i]) or v[i] > best[k[i]][0]: best[k[i]] = [v[i], p]
	var outl: Array = []
	for k in best: outl.append(best[k][1])
	return outl

func _shape(m: Mesh) -> ConcavePolygonShape3D:
	if _shape_cache.has(m): return _shape_cache[m]
	var s: ConcavePolygonShape3D = null
	if m.get_faces().size() >= 3:
		s = ConcavePolygonShape3D.new(); s.set_faces(m.get_faces()); s.backface_collision = true
	_shape_cache[m] = s
	return s

func _cells(ab: AABB) -> Array:
	var c: Array = []
	var a := (ab.position / 6.0).floor(); var b := (ab.end / 6.0).floor()
	if (b - a).length() > 40: return c
	for x in range(int(a.x), int(b.x) + 1):
		for y in range(int(a.y), int(b.y) + 1):
			for z in range(int(a.z), int(b.z) + 1): c.append(Vector3i(x, y, z))
	return c

## ---------------------------------------------------------------- vertex tracks
func _tracks(pc: Dictionary) -> Array:
	if pc.kind == "script": return _script_tracks(pc)
	var arr := _arrays(pc.mesh, pc.surf)
	if arr.is_empty(): return []
	var V: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	if V.is_empty(): return []
	var N = arr[Mesh.ARRAY_NORMAL]; var C = arr[Mesh.ARRAY_COLOR]; var U = arr[Mesh.ARRAY_TEX_UV]; var U2 = arr[Mesh.ARRAY_TEX_UV2]
	var x: Transform3D = pc.x
	var mat: ShaderMaterial = pc.mat
	var P := _params(mat, pc.fam)
	# pick the vertices that move most (measured at a few moments), then track them over time
	var ids: Array = range(V.size())
	if ids.size() > 1500:
		var rng := RandomNumberGenerator.new(); rng.seed = V.size()
		var pick: Array = []
		for i in 1500: pick.append(rng.randi_range(0, V.size() - 1))
		ids = pick
	var score: Array = []
	for i in ids:
		var v := _vin(V, N, C, U, U2, i)
		var m := 0.0
		var dk := _damp(P, x * v.p)
		for t in [0.0, 1.3, 2.9, 4.4, 7.1]: m = maxf(m, _disp(pc.fam, P, v, x, t).length() * dk)
		score.append([m, i])
	score.sort_custom(func(a, b): return a[0] > b[0])
	if score.is_empty() or score[0][0] < 0.005: return []
	var tracks: Array = []
	var steps := int(secs / STEP)
	for k in mini(MAXV, score.size()):
		if score[k][0] < score[0][0] * 0.3: break
		var v := _vin(V, N, C, U, U2, score[k][1])
		var rest: Vector3 = x * v.p
		var dk := _damp(P, rest)
		var ps := PackedVector3Array()
		for s in steps: ps.append(rest + _disp(pc.fam, P, v, x, s * STEP) * dk)
		tracks.append([rest, ps])
	return tracks

func _script_tracks(pc: Dictionary) -> Array:
	var mi := pc.node as MeshInstance3D
	if not is_instance_valid(mi): return []
	var faces := mi.mesh.get_faces()
	if faces.is_empty(): return []
	var xs: Array = pc.poses
	var x0: Transform3D = xs[0]
	# the vertices that move most between the first pose and the others
	var ids: Array = []
	var stepv := maxi(1, faces.size() / 600)
	for i in range(0, faces.size(), stepv): ids.append(i)
	var score: Array = []
	for i in ids:
		var m := 0.0
		for x in xs: m = maxf(m, ((x as Transform3D) * faces[i] - x0 * faces[i]).length())
		score.append([m, i])
	score.sort_custom(func(a, b): return a[0] > b[0])
	var tracks: Array = []
	for k in mini(MAXV, score.size()):
		if score[k][0] < 0.005: break
		var lv: Vector3 = faces[score[k][1]]
		var ps := PackedVector3Array()
		for x in xs: ps.append((x as Transform3D) * lv)
		tracks.append([x0 * lv, ps])
	return tracks

func _arrays(m: Mesh, s: int) -> Array:
	var k := [m, s]
	if not _arr_cache.has(k): _arr_cache[k] = m.surface_get_arrays(s) if s < m.get_surface_count() else []
	return _arr_cache[k]

func _vin(V, N, C, U, U2, i: int) -> Dictionary:
	return { p = V[i], n = (N[i] if N != null and N.size() > i else Vector3.UP), c = (C[i] if C != null and C.size() > i else Color(1, 1, 1, 1)),
		uv = (U[i] if U != null and U.size() > i else Vector2.ZERO), uv2 = (U2[i] if U2 != null and U2.size() > i else Vector2.ZERO) }

## ---------------------------------------------------------------- the families' vertex maths (as the shaders run on PC)
func _family(m: Material) -> String:
	if not (m is ShaderMaterial) or (m as ShaderMaterial).shader == null: return ""
	var c := (m as ShaderMaterial).shader.code
	var vi := c.find("void vertex()")
	if vi < 0: return ""
	var body := c.substr(vi, 2400)
	var e := body.find("\n}")
	if e > 0: body = body.substr(0, e)
	if not body.contains("TIME"): return ""
	if c.contains("global uniform float wind_gust;") and c.contains("float w = vcol.a;"): return "life144"
	if c.contains("vec3 P = vec3(") and c.contains("uniform float hang"): return "life147"
	if c.contains("float outer = info.x;"): return "leaf_clump"
	if c.contains("uniform float wind = 0.09;"): return "grass_tuft"
	if c.contains("float up = clamp(VERTEX.y + 0.6, 0.0, 1.6);"): return "garden_foliage"
	if c.contains("float k = clamp(-VERTEX.y * 1.4 + 0.15, 0.0, 1.0);"): return "terrace_cloth"
	if c.contains("uniform float mode = 0.0;   // 0: hangs"): return "route_pennant"
	if c.contains("uniform vec3 wind = vec3(0.0, 0.0, 1.0);"): return "mast_flag"
	var id := (m as ShaderMaterial).shader.resource_path.get_file()
	if id == "": id = c.substr(0, 120).replace("\n", " ")
	unported[id] = int(unported.get(id, 0)) + 1
	return ""

func _params(m: ShaderMaterial, fam: String) -> Dictionary:
	var c := m.shader.code
	var P := { patched = c.contains("wind225") }
	for k in ["mode", "amp", "bmin", "bsize", "speed", "hang", "sway", "flutter", "wind", "gust"]:
		var v = m.get_shader_parameter(k)
		if v == null: v = _default(c, k)
		P[k] = v
	if fam == "mast_flag": P.gust = 1.0          # a full mast gust
	P.zones = m.get_shader_parameter("s300_z") if c.contains("s300_f") else null   # sway300's damp zones on this copy
	P.ks = m.get_shader_parameter("s300_k")
	return P

## sway300's damp factor at a rest point (same maths as its shader head)
func _damp(P: Dictionary, p: Vector3) -> float:
	if P.zones == null: return 1.0
	var f := 1.0
	for i in (P.zones as PackedVector4Array).size():
		var z: Vector4 = P.zones[i]
		if z.w > 0.0: f = minf(f, lerpf(P.ks[i], 1.0, smoothstep(z.w, z.w + 0.4, p.distance_to(Vector3(z.x, z.y, z.z)))))
	return f

func _default(code: String, k: String):
	for ln in code.split("\n"):
		var s := ln.strip_edges()
		if s.begins_with("uniform ") and (s.contains(" " + k + " =") or s.contains(" " + k + "=")):
			var v := s.get_slice("=", 1).get_slice(";", 0).strip_edges()
			if v.begins_with("vec3("):
				var p := v.trim_prefix("vec3(").trim_suffix(")").split(",")
				return Vector3(float(p[0]), float(p[1]), float(p[2]))
			return float(v)
	return 0.0 if k != "bsize" else Vector3.ONE

func _g(p: Vector3, t: float, P: Dictionary, old: float) -> float:
	return W225.strength_at(p, t) if P.patched else old

## world offset of vertex v at time t
func _disp(fam: String, P: Dictionary, v: Dictionary, x: Transform3D, t: float) -> Vector3:
	var B := x.basis
	var o := x.origin
	var dw := W225.dir()
	var W := Vector3(dw.x, 0, dw.y); var X := Vector3(-dw.y, 0, dw.x)
	var s_avg := 0.5 * (B.x.length() + B.z.length())
	var V: Vector3 = v.p
	match fam:
		"life144":
			var ph := o.x * 0.37 + o.z * 0.53
			var gust := _g(o, t, P, 0.75 + 0.25 * sin(t * 0.33 + ph * 0.21)) * (1.0 + 0.9 * 1.0)
			var amp: float = P.amp; var bmin: Vector3 = P.bmin; var bsize: Vector3 = P.bsize; var mode: float = P.mode
			var sc := maxf(B.x.length(), 0.001)
			var l := Vector3.ZERO
			if mode < 0.5:
				var w := clampf((V.z - bmin.z) / maxf(bsize.z, 0.01), 0, 1); w *= w
				l.y = (sin(t * 1.5 + ph + V.x * 0.8) + 0.4 * sin(t * 2.9 + ph * 1.7 + V.x * 1.9)) * 0.045 * w * gust * amp
				l.z = sin(t * 1.1 + ph) * 0.02 * w * gust * amp
			elif mode < 1.5:
				var c := Vector2(bmin.x, bmin.z) + Vector2(bsize.x, bsize.z) * 0.5
				var d := Vector2(V.x, V.z) - c
				var w := smoothstep(0.45, 1.0, d.length() / maxf(bsize.x * 0.5, 0.01))
				l.y = sin(t * 1.7 + ph + atan2(d.y, d.x) * 3.0) * 0.035 * w * gust * amp
			elif mode < 2.5:
				var w := clampf((bmin.y + bsize.y - V.y) / maxf(bsize.y, 0.01), 0, 1); w *= w
				if P.patched:
					return (W * ((0.75 + 0.6 * sin(t * 1.2 + ph + V.x * 0.7) + 0.2 * sin(t * 2.3 + V.x * 2.0)) * 0.07 * w * gust * amp) + X * (sin(t * 0.9 + ph * 1.3) * 0.02 * w * gust * amp)) * s_avg
				l.z = (sin(t * 1.2 + ph + V.x * 0.7) + 0.3 * sin(t * 2.3 + V.x * 2.0)) * 0.07 * w * gust * amp
				l.x = sin(t * 0.9 + ph * 1.3) * 0.02 * w * gust * amp
			elif mode < 3.5:
				var w := 0.3 + 0.7 * clampf((V.y - bmin.y) / maxf(bsize.y, 0.001), 0, 1)
				var a := 0.045 * amp * gust / sc
				if P.patched:
					return (W * ((0.7 + 0.6 * sin(t * 1.35 + ph + V.y * 2.0)) * a * w) + X * (cos(t * 1.1 + ph * 1.3 + V.y * 2.0) * a * w * 0.35)) * s_avg
				l.x = sin(t * 1.35 + ph + V.y * 2.0) * a * w
				l.z = cos(t * 1.1 + ph * 1.3 + V.y * 2.0) * a * w * 0.8
			elif mode < 4.5:
				var w := clampf((V.x - bmin.x) / maxf(bsize.x, 0.01), 0, 1)
				l.z = sin(t * 3.0 + ph - V.x * 7.0) * 0.07 * w * gust * amp
				l.y = sin(t * 2.3 + ph - V.x * 5.0) * 0.02 * w * gust * amp
			else:
				var w: float = (v.c as Color).a
				l = (v.n as Vector3) * sin(t * 2.6 + ph + V.dot(Vector3(1.3, 0.6, 1.1)) * 3.0) * 0.07 * w * gust * amp
				if P.patched: return B * l + W * (0.05 * w * gust * amp) * s_avg
			return B * l
		"life147":
			var mode: float = P.mode; var amp: float = P.amp; var speed: float = P.speed
			var Wl := W if P.patched else Vector3(0.85, 0, 0.53)
			var Pl := Vector3(-dw.y, 0, dw.x) if P.patched else Vector3(-0.53, 0, 0.85)
			var c: Color = v.c
			if mode < 0.5:
				var ph := o.x * 0.9 + o.z * 1.3
				var gust := _g(o, t, P, 0.75 + 0.25 * sin(t * 0.33 + ph * 0.21))
				var sy := B.y.length()
				var wv := x * V
				var h := maxf(o.y + float(P.hang) * sy - wv.y, 0.0)
				var s1 := 0.4 + 0.6 * sin(t * speed + ph) + 0.22 * sin(t * speed * 1.9 + ph * 1.7)
				var s2 := 0.45 * cos(t * speed * 0.8 + ph * 1.2)
				return (Wl * s1 + Pl * s2) * amp * gust * h
			elif mode < 1.5:
				var ph := V.x * 0.31 + V.z * 0.47
				var gust := _g(o, t, P, 0.75 + 0.25 * sin(t * 0.33 + ph * 0.21))
				var lat := Vector3(c.r * 2 - 1, 0, c.g * 2 - 1)
				var s := sin(t * speed + ph) + 0.35 * sin(t * speed * 2.2 + ph * 1.6 + 1.0)
				return B * (lat * s * amp * c.a * gust + Vector3(0, 0.12 * absf(s) * amp * c.a * gust, 0))
			else:
				var ph := V.x * 0.37 + V.z * 0.53
				var gust := _g(o, t, P, 0.75 + 0.25 * sin(t * 0.33 + ph * 0.21))
				var s := sin(t * speed + ph + V.dot(Vector3(1.3, 0.6, 1.1)) * 3.0) + 0.4 * sin(t * speed * 1.9 + ph * 1.7 + V.dot(Vector3(0.7, 1.1, 0.4)) * 2.0)
				return B * ((v.n as Vector3) * s * amp * c.a * gust)
		"leaf_clump":
			var ph := o.x * 0.31 + o.z * 0.23
			var outer: float = (v.uv2 as Vector2).x
			var sway: float = P.sway; var fl: float = P.flutter
			if P.patched:
				var g := W225.strength_at(o, t)
				return (W * ((0.6 + 0.55 * sin(t * 1.25 + ph)) * sway * outer * g) + X * (cos(t * 1.05 + ph * 1.3) * sway * outer * 0.3 * g)) * s_avg \
					+ B * ((v.n as Vector3) * sin(t * 4.3 + (v.uv2 as Vector2).y * 40.0 + ph) * fl * outer * (0.4 + 0.6 * g))
			return B * (Vector3(sin(t * 1.25 + ph) * sway * outer, 0, cos(t * 1.05 + ph * 1.3) * sway * outer * 0.8) + (v.n as Vector3) * sin(t * 4.3 + (v.uv2 as Vector2).y * 40.0 + ph) * fl * outer)
		"grass_tuft":
			var ph := o.x * 0.45 + o.z * 0.37
			var k: float = (v.uv as Vector2).y * (v.uv as Vector2).y
			var wind: float = P.wind
			if P.patched:
				var g := W225.strength_at(o, t)
				var gust := 0.65 + 0.45 * sin(t * 1.6 + ph) + 0.2 * sin(t * 3.1 + ph * 2.1)
				return (W * (gust * wind * k * g) + X * (cos(t * 1.3 + ph) * wind * 0.25 * k * g)) * s_avg
			var gu := sin(t * 1.6 + ph) * 0.7 + sin(t * 3.1 + ph * 2.1) * 0.3
			return B * Vector3(gu * wind * k, 0, cos(t * 1.3 + ph) * wind * 0.6 * k)
		"garden_foliage":
			var wp := x * V
			var ph := wp.x * 0.35 + wp.z * 0.27
			var up := clampf(V.y + 0.6, 0.0, 1.6)
			var sway: float = P.sway
			if P.patched:
				var g := W225.strength_at(wp, t)
				return (W * ((0.6 + 0.55 * sin(t * 1.3 + ph)) * sway * up * g) + X * (cos(t * 1.1 + ph * 1.3) * sway * up * 0.3 * g)) * s_avg
			return B * Vector3(sin(t * 1.3 + ph) * sway * up, 0, cos(t * 1.1 + ph * 1.3) * sway * up)
		"terrace_cloth":
			var wp := x * V
			var k := clampf(-V.y * 1.4 + 0.15, 0.0, 1.0)
			var s := sin(t * 3.1 + wp.x * 1.3 + wp.z * 0.9) + 0.5 * sin(t * 5.3 + wp.y * 2.0 + wp.x)
			var amp: float = P.amp
			if P.patched:
				var g := W225.strength_at(wp, t)
				return (W * ((0.3 + 0.75 * s) * amp * k * 2.0 * g) + X * (sin(t * 2.2 + wp.z * 1.7) * amp * k * g)) * s_avg
			return B * Vector3(sin(t * 2.2 + wp.z * 1.7) * amp * k, 0, s * amp * k * 3.0)
		"route_pennant":
			var ph := o.x * 0.37 + o.z * 0.53
			var mode: float = P.mode
			var w := clampf(-V.y * 2.0, 0, 1) if mode < 0.5 else clampf((V.x - 0.12) * 1.3, 0, 1)
			var s := sin(t * (3.1 if mode < 0.5 else 1.7) + ph + V.y * 1.3 + V.x * 2.0)
			if P.patched:
				var g := W225.strength_at(o, t)
				if mode < 0.5: return (W * ((0.15 + s) * w * 0.12 * g) + X * (s * w * 0.03 * g)) * s_avg
				return B * Vector3(0, 0, s * w * 0.06 * g)
			return B * Vector3(s * w * 0.04 if mode < 0.5 else 0.0, 0, s * w * (0.14 if mode < 0.5 else 0.06))
		"mast_flag":
			var k: float = (v.uv as Vector2).y
			var gust: float = P.gust
			var w := (0.4 * W225.strength_at(o, t) if P.patched else 0.4) + gust * 1.1
			var ph := t * (5.0 + gust * 9.0) + (v.uv as Vector2).x * 2.3 + k * 2.0
			var wl: Vector3 = (B.inverse() * W).normalized() if P.patched else (P.wind as Vector3)
			var l := (wl * (0.15 + 0.35 * w) + Vector3(0, 0.6, 0) * sin(ph) * 0.35 * w + wl.cross(Vector3.UP) * cos(ph * 1.3) * 0.2 * w) * k
			return B * l
	return Vector3.ZERO

## ---------------------------------------------------------------- helpers
func _skip_node(n: Node) -> bool:
	var p := n
	for i in 14:
		if p == null or p == Game.level: return false
		if p is CharacterBody3D or p is RigidBody3D or p is Skeleton3D or p is GPUParticles3D or p is CPUParticles3D: return true
		var nm := String(p.name)
		if nm.begins_with("Crowd") or nm.contains("Citizen") or nm == "SkyWorld" or nm.contains("Sky") and nm.contains("World"): return true
		p = p.get_parent()
	return false

func _plant(g: GeometryInstance3D) -> bool:
	var mats: Array = []
	if g.material_override: mats.append(g.material_override)
	var m: Mesh = (g as MeshInstance3D).mesh if g is MeshInstance3D else ((g as MultiMeshInstance3D).multimesh.mesh if g is MultiMeshInstance3D else null)
	if m:
		for s in m.get_surface_count():
			if g is MeshInstance3D and (g as MeshInstance3D).get_surface_override_material(s): mats.append((g as MeshInstance3D).get_surface_override_material(s))
			elif m.surface_get_material(s): mats.append(m.surface_get_material(s))
	for mt in mats:
		var f := _family_quiet(mt)
		if f in ["leaf_clump", "grass_tuft", "garden_foliage"]: return true
		if f == "life144" and absf(float((mt as ShaderMaterial).get_shader_parameter("mode")) - 3.0) < 0.5: return true
	var nm := String(g.name).to_lower()
	return nm.contains("leaf") or nm.contains("grass") or nm.contains("hedge") or nm.contains("foliage") or nm.contains("ivy") or nm.contains("vine")

func _family_quiet(m: Material) -> String:
	var keep := unported.duplicate()
	var f := _family(m)
	unported = keep
	return f

func _anim_kind(n: Node) -> String:
	var p := n
	for i in 6:
		if p == null: break
		var nm := String(p.name).to_lower()
		for k in ["crane", "ship", "boat", "lift", "fan", "rotor", "turbine", "trolley", "gantry", "sign", "lamp", "hook", "belt", "door", "gate", "cable", "pallet", "barge", "blimp", "bird"]:
			if nm.contains(k): return k
		p = p.get_parent()
	return "moving"

## what a piece is: its mesh (type or resource name, size) and the script that built / drives it
func _desc(n) -> String:
	if not is_instance_valid(n): return "?"
	var m: Mesh = (n as MeshInstance3D).mesh if n is MeshInstance3D else ((n as MultiMeshInstance3D).multimesh.mesh if n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh else null)
	var md := "?"
	if m:
		md = m.resource_path.get_file() if m.resource_path != "" else (m.resource_name if m.resource_name != "" else m.get_class())
		md += " %s" % m.get_aabb().size.snapped(Vector3.ONE * 0.1)
	var sc := ""
	var p: Node = n
	for i in 8:
		if p == null: break
		if p.get_script(): sc = (p.get_script() as Script).resource_path.get_file(); break
		p = p.get_parent()
	return md + (" @" + sc if sc != "" else "") + " at %s" % (n as Node3D).global_position.snapped(Vector3.ONE * 0.1)

func _path(n) -> String:
	if not is_instance_valid(n): return "(freed)"
	var s := []
	for i in 5:
		if n == null or n == Game.level: break
		s.append(String(n.name)); n = n.get_parent()
	return "/".join(s)

func _write() -> void:
	rows.sort_custom(func(a, b): return a[5] > b[5])
	var f := FileAccess.open(out + ".tsv", FileAccess.WRITE)
	f.store_line("kind\tfamily\tpath\tarea\tmax_sway_m\tmax_pen_m\tshare_through\tinto\tat\tof_instances")
	for r in rows:
		var at: Vector3 = r[8]
		f.store_line("%s\t%s\t%s\t%s\t%.3f\t%.3f\t%.3f\t%s\t%.1f,%.1f,%.1f\t%d" % [r[0], r[1], r[2], r[3], r[4], r[5], r[6], r[7], at.x, at.y, at.z, r[9]])
	f.close()
	var u := FileAccess.open(out + "_unported.txt", FileAccess.WRITE)
	for k in unported: u.store_line("%d\t%s" % [unported[k], k])
	u.close()
	var through := rows.filter(func(r): return r[5] > PEN)
	print("[sway300] done: %d moving pieces swept, %d pass through something by > %d cm" % [rows.size(), through.size(), int(PEN * 100)])
