extends Node
## img496 census (`--img496-probe=<file> --img496-routes=<dir of reach418 route tsv>`, `--img496-wait=<s>`, default 26):
## what Vesk walks right past, and how sharp it is there. Run it under xvfb + gl_compatibility + `--draw309-pc` (headless
## has no multimesh transforms). Every drawn mesh is sampled (area weighted), and a sample counts when it lies within
## 3 m of a recorded route point and faces it with no collider in between. One row per material:
##   near m2, kind (std, or the shader file), px_m = albedo texels per metre (median; triplanar or by UV), stretch = p90 UV
##   anisotropy, mips, nrm / rgh / det = has a normal / roughness / detail map, rough, metal, albedo size and file,
##   how many meshes, the spot with most of it, the mesh path
const REACH := 3.0
var out := "user://img496.tsv"
var dir := ""
var wait := 26.0
var t := 0.0
var cells := {}                      # Vector3i (1 m) -> nearest route point (chest height)
var coarse := {}                     # the same, 4 m
var geo := {}
var rows := {}
var space: PhysicsDirectSpaceState3D
var rays := 0
var hidden := 0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_viewport().disable_3d = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--img496-probe="): out = a.get_slice("=", 1)
		if a.begins_with("--img496-routes="): dir = a.get_slice("=", 1)
		if a.begins_with("--img496-wait="): wait = float(a.get_slice("=", 1))

func _physics_process(dt: float) -> void:
	t += dt
	if t < wait: return
	set_physics_process(false)
	_route()
	_run()
	get_tree().quit()

func _route() -> void:
	var seen := {}
	for fn in DirAccess.get_files_at(dir):
		if not fn.ends_with(".tsv"): continue
		var f := FileAccess.open(dir.path_join(fn), FileAccess.READ)
		f.get_line()
		while not f.eof_reached():
			var c := f.get_line().split("\t")
			if c.size() < 4 or c[-1] != "1": continue
			var p := Vector3(float(c[1]), float(c[2]) + 1.0, float(c[3]))
			var k := Vector3i(p.floor())
			if seen.has(k): continue
			seen[k] = true
			for x in range(-3, 4): for y in range(-3, 4): for z in range(-3, 4):
				var q := k + Vector3i(x, y, z)
				var d := (Vector3(q) + Vector3.ONE * 0.5).distance_to(p)
				if d > REACH + 0.5: continue
				if not cells.has(q) or (cells[q] as Vector3).distance_to(Vector3(q) + Vector3.ONE * 0.5) > d: cells[q] = p
	for q: Vector3i in cells: coarse[Vector3i((Vector3(q) / 4.0).floor())] = true
	print("[img496] route cells %d from %d spots" % [cells.size(), seen.size()])

func _box_near(b: AABB) -> bool:
	var lo := Vector3i((b.position / 4.0).floor()); var hi := Vector3i((b.end / 4.0).floor())
	var n := hi - lo + Vector3i.ONE
	if n.x * n.y * n.z > 4000: return true
	for x in range(lo.x, hi.x + 1): for y in range(lo.y, hi.y + 1): for z in range(lo.z, hi.z + 1):
		if coarse.has(Vector3i(x, y, z)): return true
	return false

## a surface's area samples: [points, normals, area each, px-per-uv-metre each, anisotropy each]
func _samples(m: Mesh, s: int) -> Array:
	var key := [m, s]
	if geo.has(key): return geo[key]
	var arr := m.surface_get_arrays(s)
	var res := [PackedVector3Array(), PackedVector3Array(), PackedFloat32Array(), PackedFloat32Array(), PackedFloat32Array()]
	geo[key] = res
	if arr.is_empty() or arr[Mesh.ARRAY_VERTEX] == null: return res
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
	var n := ix.size() / 3
	var step := maxi(1, n / 3000)
	for k in range(0, n, step):
		var a := ix[k * 3]; var b := ix[k * 3 + 1]; var c := ix[k * 3 + 2]
		var e1 := v[b] - v[a]; var e2 := v[c] - v[a]
		var cr := e2.cross(e1)                                   # Godot winds clockwise
		var ar := cr.length() * 0.5
		if ar < 1e-7: continue
		var dn := 0.0; var an := 1.0
		if uv.size():
			var d1 := uv[b] - uv[a]; var d2 := uv[c] - uv[a]
			var ua := absf(d1.cross(d2)) * 0.5
			dn = sqrt(ua / ar)
			var x := e1.normalized(); var y := cr.normalized().cross(x)
			var q2 := Vector2(e2.dot(x), e2.dot(y)); var l := e1.length()
			if absf(q2.y) > 1e-6:
				var ju := d1 / l; var jv := (d2 - ju * q2.x) / q2.y
				var tr := ju.length_squared() + jv.length_squared(); var dt := absf(ju.cross(jv))
				var di := sqrt(maxf(tr * tr / 4.0 - dt * dt, 0.0))
				an = sqrt((tr / 2.0 + di) / maxf(tr / 2.0 - di, 1e-12))
		var cnt := clampi(ceili(ar), 1, 100)
		for i in cnt:
			var r1 := sqrt(fposmod(0.5 + i * 0.7548776662, 1.0)); var r2 := fposmod(0.5 + i * 0.5698402910, 1.0)
			res[0].append(v[a] + e1 * (r1 * (1.0 - r2)) + e2 * (r1 * r2))
			res[1].append(cr.normalized()); res[2].append(ar * step / cnt); res[3].append(dn); res[4].append(an)
	return res

static func tex_of(m: Material) -> Texture:
	if m is BaseMaterial3D: return (m as BaseMaterial3D).albedo_texture
	if m is ShaderMaterial and (m as ShaderMaterial).shader:
		for u in (m as ShaderMaterial).shader.get_shader_uniform_list():
			var x: Variant = (m as ShaderMaterial).get_shader_parameter(u.name)
			if x is Texture: return x
	return null

func _run() -> void:
	space = get_viewport().world_3d.direct_space_state
	var t0 := Time.get_ticks_msec(); var slow := {}
	for g: GeometryInstance3D in Game.level.find_children("*", "GeometryInstance3D", true, false):
		if not (g is MeshInstance3D or g is MultiMeshInstance3D) or not g.is_visible_in_tree(): continue
		if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY or g.is_in_group("player"): continue
		var up: Node = g; var skip := false
		while up and up != Game.level:
			if up is CharacterBody3D: skip = true; break
			up = up.get_parent()
		if skip: continue
		var m: Mesh = g.mesh if g is MeshInstance3D else (g.multimesh.mesh if g.multimesh else null)
		if m == null: continue
		var xs := [g.global_transform]
		if g is MultiMeshInstance3D:
			xs = []
			for i in (g.multimesh.instance_count if g.multimesh.visible_instance_count < 0 else g.multimesh.visible_instance_count): xs.append(g.global_transform * g.multimesh.get_instance_transform(i))
		var t1 := Time.get_ticks_usec()
		for x: Transform3D in xs:
			if not _box_near(x * m.get_aabb()): continue
			for s in m.get_surface_count():
				var mat: Material = g.material_override
				if mat == null: mat = (g as MeshInstance3D).get_active_material(s) if g is MeshInstance3D else m.surface_get_material(s)
				if mat == null: continue
				_near(g, m, s, mat, x)
		slow[g] = Time.get_ticks_usec() - t1
	var o := slow.keys(); o.sort_custom(func(a, b): return slow[a] > slow[b])
	for k in o.slice(0, 5): print("[img496] slow %d ms %s" % [slow[k] / 1000, Game.level.get_path_to(k)])
	print("[img496] %d of %d samples hidden" % [hidden, rays])
	_write()
	print("[img496] %d materials within %.0f m in %d ms, texture memory %.1f MB -> %s" % [rows.size(), REACH, Time.get_ticks_msec() - t0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0, out])

func _near(g: GeometryInstance3D, m: Mesh, s: int, mat: Material, x: Transform3D) -> void:
	var q := _samples(m, s)
	var sc := absf(x.basis.determinant()) ** (1.0 / 3.0)
	if sc < 1e-5: return
	var nb := x.basis.inverse().transposed()
	var r: Dictionary = rows.get(mat, {})
	for i in q[0].size():
		var p: Vector3 = x * q[0][i]
		var c: Variant = cells.get(Vector3i(p.floor()))
		if c == null: continue
		if (nb * q[1][i]).dot(c - p) <= 0.0 or (c as Vector3).distance_to(p) > REACH: continue
		if r.is_empty():
			r = {"m2": 0.0, "px": {}, "an": 0.0, "meshes": {}, "spot": {}}
			rows[mat] = r
		rays += 1
		var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(c, p))     # behind a wall or under the floor: not seen
		if not h.is_empty() and (h.position as Vector3).distance_to(p) > 0.3: hidden += 1; continue
		var a: float = q[2][i] * sc * sc
		r.m2 += a
		var b := roundi(log(maxf(q[3][i] / sc, 1e-4)) * 10.0)     # log buckets, 10% wide
		r.px[b] = float(r.px.get(b, 0.0)) + a
		if q[4][i] > 3.0: r.an += a
		var pk := str(Game.level.get_path_to(g))
		r.meshes[pk] = float(r.meshes.get(pk, 0.0)) + a
		var sk := Vector3i((p / 3.0).round())
		var e: Array = r.spot.get(sk, [0.0, p, c]); e[0] += a; r.spot[sk] = e

func _write() -> void:
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_line("m2\tkind\tpx_m\tstretch%\tmips\tnrm\trgh\tdet\trough\tmetal\tsize\ttex\tuv\tmeshes\tat\tfrom\tcol\tmesh")
	var l := rows.keys()
	l.sort_custom(func(a, b): return rows[a].m2 > rows[b].m2)
	for mat: Material in l:
		var r: Dictionary = rows[mat]
		if r.m2 < 0.5: continue
		var ks: Array = r.px.keys(); ks.sort()
		var acc := 0.0; var dn := 0.0
		for k in ks:
			acc += r.px[k]
			if acc >= r.m2 * 0.5: dn = exp(k / 10.0); break
		var tx := tex_of(mat); var kind := "std"; var px := 0.0; var uv := "-"; var col := "-"; var fl := ["-", "-", "-", -1.0, -1.0]
		var sz := Vector2i.ZERO; var mips := "-"
		if tx is Texture2D:
			sz = Vector2i(tx.get_width(), tx.get_height())
			var im: Image = (tx as Texture2D).get_image()
			mips = "y" if im and im.has_mipmaps() else "n"
		if mat is BaseMaterial3D:
			var bm := mat as BaseMaterial3D
			px = (bm.uv1_scale.x if bm.uv1_triplanar else dn * sqrt(absf(bm.uv1_scale.x * bm.uv1_scale.y))) * sqrt(float(sz.x * sz.y))
			uv = ("tri" if bm.uv1_triplanar else "uv") + " %.2f" % bm.uv1_scale.x
			fl = ["y" if bm.normal_enabled and bm.normal_texture else "n", "y" if bm.roughness_texture else "n", "y" if bm.detail_enabled else "n", bm.roughness, bm.metallic]
			if bm.shading_mode == 0: kind = "unshaded"
			elif bm.transparency: kind = "std-a%d" % bm.transparency
			col = bm.albedo_color.to_html(false) + ("v" if bm.vertex_color_use_as_albedo else "") + ("c" if bm.cull_mode else "") + ("w" if bm.uv1_world_triplanar else "")
			if bm.emission_enabled: kind += "+e"; col += "/%s*%.1f" % [bm.emission.to_html(false), bm.emission_energy_multiplier]
		else:
			var sh := (mat as ShaderMaterial).shader
			kind = sh.resource_path.get_file() if sh and sh.resource_path else "sh:" + str(sh.code.length() if sh else 0)
			var ts: Variant = (mat as ShaderMaterial).get_shader_parameter("tex_scale")
			if ts is float: px = ts * sz.x; uv = "tri %.2f" % ts
		var ms: Array = r.meshes.keys(); ms.sort_custom(func(a, b): return r.meshes[a] > r.meshes[b])
		var sp: Array = r.spot.values(); sp.sort_custom(func(a, b): return a[0] > b[0])
		f.store_line("%.1f\t%s\t%.0f\t%.0f\t%s\t%s\t%s\t%s\t%.2f\t%.2f\t%dx%d\t%s\t%s\t%d\t%.1f,%.1f,%.1f\t%.1f,%.1f,%.1f\t%s\t%s" % [r.m2, kind, px, 100.0 * r.an / r.m2, mips, fl[0], fl[1], fl[2], fl[3], fl[4], sz.x, sz.y,
			(tx.resource_path.get_file() if tx and tx.resource_path else ("(code)" if tx else "-")), uv, ms.size(), sp[0][1].x, sp[0][1].y, sp[0][1].z, sp[0][2].x, sp[0][2].y, sp[0][2].z, col, str(ms[0]).right(80)])
