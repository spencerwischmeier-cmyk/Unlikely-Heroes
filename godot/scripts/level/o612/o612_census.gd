extends Node
## o612 census (dev only, xvfb): `--o612-census`. What the close-up shape pieces of 2026-12-22 cost the graphics card. For each of
## their meshes: triangles in full, every far version with the distance it takes over at (1 px at 1920 wide), copies, group size,
## draw distance and shadow; then the triangles drawn from every checkpoint in four directions, and in the sun's
## shadow (within 160 m), as the engine picks them (a group at its nearest point) and if each copy were picked on its own.
const D506 := preload("res://scripts/level/draw506/draw506.gd")
const WAIT := 75.0            # s: after lod500, sph557, zone585, draw506
var t := 0.0
var _names := {}              # mesh id -> [piece, what]
var _info := {}               # mesh id -> [[tris, [[edge, tris]..]] per surface]

func _process(dt: float) -> void:
	t += dt; get_viewport().disable_3d = true
	if t < WAIT: return
	set_process(false)
	if OS.get_cmdline_user_args().has("--o612-real"): await _real()
	else: _run()
	get_tree().quit()

## `--o612-real`: the draws the engine itself reports for the route kits, the plaza and docks dressing, the bushes and the cords (picture
## and shadows together), paused. Its triangle count is no use here: it leaves out the number of copies of a group drawn as a far version.
func _real() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS; get_tree().paused = true
	var vp := get_viewport(); vp.mesh_lod_threshold = get_tree().root.size.x / 1920.0
	var cam := Camera3D.new(); add_child(cam); cam.fov = 75.0; cam.far = 4000.0; cam.make_current()
	for g in get_tree().root.find_children("*", "VisualInstance3D", true, false):      # software rendering: only the props this piece is about
		var at := String(g.get_path())
		if g is Light3D: g.visible = g is DirectionalLight3D
		elif not (at.contains("/RoutesLook/") or at.contains("/Look64/") or at.contains("String539Cord") or at.contains("React44")): g.layers = 0
	vp.disable_3d = false
	var cps: Array = Game.level.checkpoints; var sum := [0, 0, 0, 0]
	for i in [1, 3, 5, 7, 9]:
		for yaw in [30.0, 210.0]:
			cam.global_transform = Transform3D(Basis.from_euler(Vector3(-0.08, deg_to_rad(yaw), 0)), cps[i].pos + Vector3(0, 2.6, 0))
			for k in 2: await RenderingServer.frame_post_draw
			var r := [vp.get_render_info(0, 1), vp.get_render_info(0, 2), vp.get_render_info(1, 1), vp.get_render_info(1, 2), vp.get_render_info(0, 0)]
			for k in 4: sum[k] += r[k]
			print("[o612] REAL cp %2d yaw %3.0f: %d draws, %d objects" % [i, yaw, r[1], r[4]])
	print("[o612] REAL sum: %d draws" % sum[1])

func _surf(m: Mesh) -> Array:
	var id := m.get_instance_id()
	if _info.has(id): return _info[id]
	var out := []
	for i in m.get_surface_count():
		var d := RenderingServer.mesh_get_surface(m.get_rid(), i)
		var n := int(d.get("index_count", 0)); if n == 0: n = int(d.get("vertex_count", 0))
		var sz := 2 if int(d.get("vertex_count", 0)) <= 65536 else 4
		var ls := []
		for l in d.get("lods", []): ls.append([float(l.edge_length), (l.index_data as PackedByteArray).size() / sz / 3])
		out.append([n / 3, ls])
	_info[id] = out
	return out

func _name_all() -> void:
	for p in ["lamp601", "post602", "posy596", "booth597", "gas598", "gate599"]:
		var made = load("res://scripts/level/%s/%s.gd" % [p, p])._made
		if made is Mesh: _names[made.get_instance_id()] = [p, p]
		if not made is Dictionary: continue
		for k in made: if made[k] is Mesh: _names[made[k].get_instance_id()] = [p, String(k)]
	var mm: Dictionary = load("res://scripts/level/mat500/mat500.gd")._made
	for k in mm: if mm[k] is Mesh and String(k).begins_with("puff"): _names[mm[k].get_instance_id()] = ["leaf603", String(k)]
	var tr: Dictionary = load("res://scripts/level/trim530/trim530.gd")._made
	for k in tr: if tr[k] is Mesh and String(k).begins_with("w_"): _names[tr[k].get_instance_id()] = ["wire606", String(k)]
	var ch: Dictionary = load("res://scripts/level/layout/chaos.gd")._meshes
	for e in [["sandbags", "sack607"], ["rubble", "grit605"]]: if ch.get(e[0]): _names[ch[e[0]].get_instance_id()] = [e[1], e[0]]
	var ks: Dictionary = load("res://scripts/level/routes/routes_look.gd")._kits
	for k in ks:
		for w in ["rt_cable_tower", "rt_cable_pylon", "rt_girder_bay"]: if String(k).contains(w) and ks[k].mesh: _names[ks[k].mesh.get_instance_id()] = ["tower593", w]

func _who(g: GeometryInstance3D, m: Mesh) -> Array:
	if _names.has(m.get_instance_id()): return _names[m.get_instance_id()]
	if g.has_meta(&"draw506") and g.get_parent() is MultiMeshInstance3D and g.get_parent().multimesh: return _names.get(g.get_parent().multimesh.mesh.get_instance_id(), [])
	var mat: Material = g.material_override if g.material_override else (m.surface_get_material(0) if m.get_surface_count() > 0 else null)
	if mat is ShaderMaterial and mat.shader and String(mat.shader.resource_path).contains("bale604"): return ["bale604", "bale"]
	return []

func _pick(su: Array, near: float, s: float, mult: float) -> int:
	var k := 0
	for e in su:
		var n: int = e[0]
		for l in e[1]:
			if near <= 0.0 or l[0] * s / (near * mult) > 1.0 / 1920.0: break
			n = l[1]
		k += n
	return k

func _run() -> void:
	_name_all()
	var cam := get_viewport().get_camera_3d(); var fov := 75.0
	var mult := 2.0 * tan(deg_to_rad(fov) * 0.5) * 1920.0 / 1080.0
	var gs := []      # [box, near.., ] per drawn group
	var seen := {}
	for g: GeometryInstance3D in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		if not g.is_visible_in_tree() or not (g is MeshInstance3D or g is MultiMeshInstance3D): continue
		var m: Mesh = g.mesh if g is MeshInstance3D else (g.multimesh.mesh if g.multimesh else null)
		if m == null: continue
		var n := 1
		if g is MultiMeshInstance3D: n = g.multimesh.visible_instance_count if g.multimesh.visible_instance_count >= 0 else g.multimesh.instance_count
		if n == 0: continue
		var w := _who(g, m); var su := _surf(m); var full := 0
		for e in su: full += e[0]
		var bb: AABB = g.global_transform * g.get_aabb()
		var past := g.get_node_or_null(g.visibility_parent) as GeometryInstance3D if not g.visibility_parent.is_empty() else null
		var c := bb.get_center(); var end := g.visibility_range_end
		if past: c = (past.global_transform * past.custom_aabb).get_center(); end = past.visibility_range_begin
		var own: PackedVector4Array = []      # the copies one by one: middle and scale
		if not w.is_empty():
			for i in n:
				var x: Transform3D = g.global_transform * (g.multimesh.get_instance_transform(i) if g is MultiMeshInstance3D else Transform3D.IDENTITY)
				var o := x * m.get_aabb().get_center(); var q := x.basis.get_scale(); own.append(Vector4(o.x, o.y, o.z, maxf(q.x, maxf(q.y, q.z))))
			var key := "%s %s%s" % [w[0], w[1], " (shadow twin)" if g.cast_shadow == 3 else ""]
			if not seen.has(key): seen[key] = [0, 0, 0.0, {}, {}, su, full, 0.0]
			var r: Array = seen[key]
			r[0] += 1; r[1] += n; r[2] = maxf(r[2], bb.size.length() * 0.5); r[3][int(end)] = 1; r[4][int(g.cast_shadow)] = 1
			for v in own: r[7] = maxf(r[7], v.w)
		var sc := g.global_transform.basis.get_scale()
		gs.append([bb, c, end, g.visibility_range_begin, su, n, maxf(sc.x, maxf(sc.y, sc.z)) / g.lod_bias, w, g.cast_shadow, own, full, m.get_aabb().size.length() * 0.5, "%s [%s] %d x%d%s" % [String(g.get_path()).trim_prefix(String(Game.level.get_path())).left(70), String(m.resource_name if m.resource_name != "" else m.get_class()).left(20), full, n, " LODS" if su.any(func(x): return not x[1].is_empty()) else " no lods"]])
	for e in gs:      # wide groups with a draw distance: how near to the player the closest piece can be when the whole group stops
		var r: float = (e[0] as AABB).size.length() * 0.5
		if e[2] > 0.0 and e[5] > 1 and e[8] != 3 and r > e[2] * 0.3: print("[o612] WIDE r %5.1f end %3.0f gap %4.0f  %d surfaces %7d tris  %s" % [r, e[2], e[2] - r, (e[4] as Array).size(), int(e[10]) * int(e[5]), e[12]])
	var ks := seen.keys(); ks.sort()
	for k in ks:
		var r: Array = seen[k]; var far := {}
		for e in r[5]: for l in e[1]: far[snappedf(l[0] * r[7] * 1920.0 / mult, 0.1)] = 1
		var ds := far.keys(); ds.sort(); var txt := ""
		for d in ds: txt += " %.0fm:%d" % [d, _pick(r[5], d + 0.06, r[7], mult)]
		print("[o612] %-34s full %6d  %3d nodes %4d copies  group r %5.1f  scale %.2f  end %s  cast %s  far%s" % [k, r[6], r[0], r[1], r[2], r[7], r[3].keys(), r[4].keys(), txt if txt != "" else " NONE"])
	var spots: Array = [Game.player.global_position]
	for c in Game.level.checkpoints: spots.append(c.pos)
	var top := {}      # everything else, by node: triangles over all views, and in the shadow
	var sum := {}; var all := [0, 0]; var nv := 0; var all_sh := 0; var worst := {}
	for si in spots.size():
		var o: Vector3 = spots[si] + Vector3(0, 2.6, 0); var line := {}; var tot := 0; var tsh := 0
		for yaw in [0.0, 90.0, 180.0, 270.0]:
			cam.top_level = true; cam.fov = fov; cam.global_transform = Transform3D(Basis.from_euler(Vector3(-0.08, deg_to_rad(yaw), 0)), o)
			var pl := cam.get_frustum(); nv += 1
			for e in gs:
				if e[8] == 3: continue
				if not _in(e, o): continue
				var c: Vector3 = (e[0] as AABB).get_center(); var rad: float = (e[0] as AABB).size.length() * 0.5; var out := false
				for p: Plane in pl: if p.distance_to(c) > rad: out = true; break
				if out: continue
				var k := _pick(e[4], o.clamp(e[0].position, e[0].end).distance_to(o), e[6], mult) * int(e[5])
				tot += k
				_add(top, e[12], k, 0, 0, 0)
				if e[7].is_empty(): continue
				var own := 0
				for v: Vector4 in e[9]:
					var at := Vector3(v.x, v.y, v.z); var rr: float = e[11] * v.w; var o2 := false
					for p: Plane in pl: if p.distance_to(at) > rr: o2 = true; break
					if not o2: own += _pick(e[4], maxf(0.0, at.distance_to(o) - rr), v.w, mult)
				_add(line, e[7][0], k, own, 0, 0)
		for e in gs:
			if e[8] == 0 or not _in(e, o): continue
			var near := o.clamp(e[0].position, e[0].end).distance_to(o)
			if near > 160.0: continue
			var k := _pick(e[4], near, e[6], mult) * int(e[5]); tsh += k
			_add(top, e[12], 0, 0, k, 0)
			if e[7].is_empty(): continue
			var own := 0
			for v: Vector4 in e[9]: own += _pick(e[4], maxf(0.0, Vector3(v.x, v.y, v.z).distance_to(o) - e[11] * v.w), v.w, mult)
			_add(line, e[7][0], 0, 0, k, own)
		all[0] += tot; all_sh += tsh
		var s := ""
		for p in line:
			_add(sum, p, line[p][0], line[p][1], line[p][2], line[p][3]); s += "  %s %d/%d sh %d" % [p, line[p][0] / 4000, line[p][1] / 4000, line[p][2] / 1000]
		print("[o612] spot %d %s: view %d k (mean of 4), shadow %d k |%s" % [si, o.round(), tot / 4000, tsh / 1000, s])
	print("[o612] MEAN view %d k, shadow %d k" % [all[0] / nv / 1000, all_sh / spots.size() / 1000])
	for p in sum: print("[o612] MEAN %-9s view %6.1f k, copy by copy %6.1f k; shadow %6.1f k, copy by copy %6.1f k" % [p, sum[p][0] / 1000.0 / nv, sum[p][1] / 1000.0 / nv, sum[p][2] / 1000.0 / spots.size(), sum[p][3] / 1000.0 / spots.size()])

	for col in [0, 2]:
		var ord := top.keys(); ord.sort_custom(func(a, b): return top[a][col] > top[b][col])
		for q in ord.slice(0, 400): print("[o612] TOP %s %7.1f k  %s" % ["view" if col == 0 else "shadow", top[q][col] / 1000.0 / (nv if col == 0 else spots.size()), q])

func _in(e: Array, o: Vector3) -> bool:
	var d := o.distance_to(e[1])
	return (e[2] <= 0.0 or d <= e[2]) and (e[3] <= 0.0 or d >= e[3])

func _add(to: Dictionary, p: String, a: int, b: int, c: int, d: int) -> void:
	if not to.has(p): to[p] = [0, 0, 0, 0]
	to[p][0] += a; to[p][1] += b; to[p][2] += c; to[p][3] += d
