extends Node
## lod500 census (dev only): `--lod500-census[=n]`. What the graphics card is asked to draw from where the camera stands:
## triangles of every mesh in view and in draw range at full detail, at the detail the engine picks (1 px rule), and which
## meshes have no simpler version. The n heaviest are listed. `--lod500-at=x,y,z,yaw` moves the view.
var t := 0.0
var info := {}                # mesh rid id -> [[tris full, [[edge length, tris]...]] per surface]
var wait := 50.0
var top := 40
var _args_pc := OS.get_cmdline_user_args().has("--draw309-pc")

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lod500-census="): top = int(a.get_slice("=", 1))
		if a.begins_with("--lod500-wait="): wait = float(a.get_slice("=", 1))

func _process(dt: float) -> void:
	t += dt; get_viewport().disable_3d = t < 1000.0 and _args_pc
	if t < wait: return
	set_process(false)
	var cam := get_viewport().get_camera_3d()
	for yaw in [0.0, 90.0, 180.0, 270.0]: _view(cam, yaw)
	_shadow(cam)
	get_tree().quit()

func _surf(m: Mesh) -> Array:
	var id := m.get_instance_id()
	if info.has(id): return info[id]
	var out := []
	var am := m as ArrayMesh
	for i in m.get_surface_count():
		var d := RenderingServer.mesh_get_surface(m.get_rid(), i)
		var n := int(d.get("index_count", 0))
		if n == 0: n = int(d.get("vertex_count", 0))
		var sz := 2 if int(d.get("vertex_count", 0)) <= 65536 else 4
		var ls := []
		for l in d.get("lods", []): ls.append([float(l.edge_length), (l.index_data as PackedByteArray).size() / sz / 3])
		out.append([n / 3, ls])
	info[id] = out
	return out

## the same surface with versions made by the engine's own simplifier (what the import does for a model file)
var made := {}
var made_us := 0
func _made(m: Mesh) -> Array:
	var id := m.get_instance_id()
	if made.has(id): return made[id]
	var t0 := Time.get_ticks_usec()
	var im := ImporterMesh.new()
	for i in m.get_surface_count():
		if m is ArrayMesh and m.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES: made[id] = _surf(m); return made[id]
		var arr := m.surface_get_arrays(i)
		if arr[Mesh.ARRAY_INDEX] == null:
			var st := SurfaceTool.new(); st.create_from_arrays(arr); st.index(); arr = st.commit_to_arrays()
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
	im.generate_lods(60.0, 25.0, [])
	var out := []
	for i in im.get_surface_count():
		var ls := []
		for l in im.get_surface_lod_count(i): ls.append([im.get_surface_lod_size(i, l), im.get_surface_lod_indices(i, l).size() / 3])
		out.append([(im.get_surface_arrays(i)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3, ls])
	made_us += Time.get_ticks_usec() - t0
	made[id] = out
	return out

func _pick(su: Array, near: float, s: float, mult: float, thr: float) -> int:
	var k := 0
	for e in su:
		var n: int = e[0]
		for l in e[1]:
			if near <= 0.0 or l[0] * s / (near * mult) > thr: break
			n = l[1]
		k += n
	return k

func _view(cam: Camera3D, yaw: float) -> void:
	var xf := cam.global_transform.rotated_local(Vector3.UP, 0.0)
	xf.basis = Basis(Vector3.UP, deg_to_rad(yaw)) * xf.basis
	var keep := cam.global_transform; cam.global_transform = xf
	var pl := cam.get_frustum()
	var hf := deg_to_rad(cam.fov)
	var asp := 1920.0 / 1080.0
	var mult := 2.0 * tan(hf * 0.5) * (asp if cam.keep_aspect == Camera3D.KEEP_HEIGHT else 1.0)
	var thr := 1.0 / 1920.0
	var full := 0; var picked := 0; var nolod := 0; var far_nolod := 0; var sh := 0
	var by := {}
	var a_sum := 0; var b_sum := 0; var gain := {}; var gl := []; var prim := []   # prim (lod556): plain shapes (spheres, tubes, rings), which never have far versions
	for g: GeometryInstance3D in Game.level.find_children("*", "GeometryInstance3D", true, false):
		if not g.is_visible_in_tree() or not (g is MeshInstance3D or g is MultiMeshInstance3D): continue
		if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
		var m: Mesh = g.mesh if g is MeshInstance3D else (g.multimesh.mesh if g.multimesh else null)
		if m == null: continue
		var bb: AABB = g.global_transform * g.get_aabb()
		var c := bb.get_center(); var r := bb.size.length() * 0.5
		var out := false
		for p: Plane in pl: out = out or p.distance_to(c) > r
		if out: continue
		var near := xf.origin.clamp(bb.position, bb.end).distance_to(xf.origin)
		if g.visibility_range_end > 0.0 and xf.origin.distance_to(c) > g.visibility_range_end + g.visibility_range_end_margin: continue
		var past := g.get_node_or_null(g.visibility_parent) as GeometryInstance3D if not g.visibility_parent.is_empty() else null      # zone585: drawn while its stand-in isn't in range
		if past and xf.origin.distance_to((past.global_transform * past.custom_aabb).get_center()) > past.visibility_range_begin: continue
		if g.visibility_range_begin > 0.0 and xf.origin.distance_to(c) < g.visibility_range_begin - g.visibility_range_begin_margin: continue
		var cnt := 1
		if g is MultiMeshInstance3D: cnt = g.multimesh.visible_instance_count if g.multimesh.visible_instance_count >= 0 else g.multimesh.instance_count
		var sc := g.global_transform.basis.get_scale(); var s := maxf(sc.x, maxf(sc.y, sc.z)) 
		var f := 0; var k := 0; var has := false
		for e in _surf(m):
			var n: int = e[0]; f += n
			for l in e[1]:
				has = true
				if near <= 0.0 or l[0] * s / g.lod_bias / (near * mult) > thr: break
				n = l[1]
			k += n
		f *= cnt; k *= cnt
		full += f; picked += k
		if not has: nolod += k; far_nolod += k if near > 40.0 else 0
		var pa := k; var pb := k
		if not has and f > 200:
			var su := _made(m)
			pa = _pick(su, near, s / g.lod_bias, mult, thr) * cnt; pb = pa
			if g is MultiMeshInstance3D:
				pb = 0
				var mb := m.get_aabb()
				for q in cnt:
					var ib: AABB = g.global_transform * g.multimesh.get_instance_transform(q) * mb
					var ic := ib.get_center(); var ir := ib.size.length() * 0.5; var o2 := false
					for p: Plane in pl: o2 = o2 or p.distance_to(ic) > ir
					if o2: continue
					var isc: Vector3 = (g.global_transform.basis * g.multimesh.get_instance_transform(q).basis).get_scale()
					pb += _pick(su, xf.origin.clamp(ib.position, ib.end).distance_to(xf.origin), maxf(isc.x, maxf(isc.y, isc.z)) / g.lod_bias, mult, thr)
		a_sum += pa; b_sum += pb
		if m is ArrayMesh and k - pa > 0:
			for lim in [0, 300, 800, 2000]:
				if f / cnt >= lim:
					if not gain.has(lim): gain[lim] = [0, {}, 0]
					gain[lim][0] += k - pa; gain[lim][1][m.get_instance_id()] = 1
		if m is ArrayMesh and k - pa > 1500: gl.append([k - pa, k, f / cnt, cnt, near, String(Game.level.get_path_to(g)).left(60)])
		if m is PrimitiveMesh and k - pa > 500: prim.append([k - pa, k, f / cnt, cnt, near, m.get_class(), String(Game.level.get_path_to(g)).left(70)])
		var key := "%s|%s" % [String(Game.level.get_path_to(g)).left(46), m.resource_path.get_file() if m.resource_path != "" else m.get_class()]
		by[key] = [k, f, near, cnt, has, r, g.visibility_range_end, pa, pb]
	cam.global_transform = keep
	print("[lod500] yaw %3.0f: full %d k tris, drawn %d k, of these without far versions %d k (%d k of them over 40 m away)" % [yaw, full / 1000, picked / 1000, nolod / 1000, far_nolod / 1000])
	print("[lod500]   %d nodes in view" % by.size())
	print("[lod500]   with far versions %d k; and if grouped props picked one by one %d k (%d meshes made in %.1f s)" % [a_sum / 1000, b_sum / 1000, made.size(), made_us / 1e6])
	for lim in gain: print("[lod500]   code-built meshes of %d or more triangles: %d k saved by %d meshes" % [lim, gain[lim][0] / 1000, gain[lim][1].size()])
	gl.sort(); gl.reverse()
	for e in gl.slice(0, top): print("[lod500]   saves %6d of %6d (%d x%d) at %.0f m  %s" % e)
	prim.sort(); prim.reverse(); var psum := 0
	for e in prim: psum += e[0]
	print("[lod500]   plain shapes: %d k could go (%d groups)" % [psum / 1000, prim.size()])
	for e in prim.slice(0, top): print("[lod500]   shape %6d of %6d (%d x%d) at %.0f m  %s %s" % e)
	var ks := by.keys(); ks.sort_custom(func(a, b): return by[a][0] > by[b][0])
	for i in mini(top, ks.size()):
		var e: Array = by[ks[i]]
		print("[lod500]   %7d of %7d -> %7d / %7d  %5.0f m r %5.0f x%-5d %s end %.0f %s" % [e[0], e[1], e[7], e[8], e[2], e[5], e[3], "lods" if e[4] else "NONE", e[6], ks[i]])

## lod572: triangles of everything that casts the sun's shadow within its reach, by who made it: in full, at the detail picked
## now, and with far versions
func _shadow(cam: Camera3D) -> void:
	var o := cam.global_position; var mult := 2.0 * tan(deg_to_rad(cam.fov) * 0.5) * 1920.0 / 1080.0; var thr := 1.0 / 1920.0
	var sum := {}; var rows := []
	for g: GeometryInstance3D in Game.level.find_children("*", "GeometryInstance3D", true, false):
		if not g.is_visible_in_tree() or not (g is MeshInstance3D or g is MultiMeshInstance3D) or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF: continue
		var m: Mesh = g.mesh if g is MeshInstance3D else (g.multimesh.mesh if g.multimesh else null)
		if m == null: continue
		var bb: AABB = g.global_transform * g.get_aabb(); var near := o.clamp(bb.position, bb.end).distance_to(o)
		if near > 160.0 or (g.visibility_range_end > 0.0 and o.distance_to(bb.get_center()) > g.visibility_range_end): continue
		var cnt := 1
		if g is MultiMeshInstance3D: cnt = g.multimesh.visible_instance_count if g.multimesh.visible_instance_count >= 0 else g.multimesh.instance_count
		var sc := g.global_transform.basis.get_scale(); var s := maxf(sc.x, maxf(sc.y, sc.z)) / g.lod_bias
		var f := 0
		for e in _surf(m): f += e[0]
		var k := _pick(_surf(m), near, s, mult, thr); var w := _pick(_made(m), near, s, mult, thr) if f > 200 else k
		var kind := "draw506 copies" if g.has_meta(&"draw506") else ("draw498 groups" if g.has_meta(&"draw498") or String(g.name).begins_with("D498") else ("other shadow-only" if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY else "casts itself"))
		if not sum.has(kind): sum[kind] = [0, 0, 0, 0]
		sum[kind][0] += 1; sum[kind][1] += f * cnt; sum[kind][2] += k * cnt; sum[kind][3] += mini(k, w) * cnt
		rows.append([(k - w) * cnt, f, cnt, near, kind, String(Game.level.get_path_to(g)).right(60)])
	for q in sum: print("[lod572] %s: %d casters, full %d k tris, drawn %d k, with far versions %d k" % [q, sum[q][0], sum[q][1] / 1000, sum[q][2] / 1000, sum[q][3] / 1000])
	rows.sort(); rows.reverse()
	for r in rows.slice(0, 25): print("[lod572]   saves %d (%d x%d) at %.0f m, %s %s" % r)
