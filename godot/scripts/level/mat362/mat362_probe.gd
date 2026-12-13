extends Node
## mat362 census: `--mat362-probe[=file]` after `--mat362-wait=s` (default 34: the late look passes and retrofits are
## done by then). `--mat362-no3d` skips drawing while waiting (xvfb). Run it under xvfb + gl_compatibility +
## `--draw309-pc` for the PC materials with real multimesh transforms (headless reads every instance as identity).
## One row per material on the level's own meshes (Vesk, bots, crowds, Dodger, cutscene sets and signs left out):
##   kind       std / shader name;  inst = mesh instances using it;  area = world m² (one side) it covers
##   alb        albedo (sRGB hex), lum = linear luminance, sat;  tex = albedo texture size or "-"
##   rough/metal/spec, nrm = normal map scale or "-", uv = uv1 scale, tri = triplanar, det = detail, cull
##   px_m       texels per metre (area-weighted median) on textured surfaces;  stretch = p90 UV anisotropy
##   rep        texture repeats across the largest instance (largest side)
##   flags      PLASTIC (flat colour, glossy dielectric: reads as plastic), DEFAULT (untouched StandardMaterial:
##              rough 1, metal 0, spec 0.5, nothing else), BRIGHT (albedo too light for PBR, clips under sun+grade),
##              SAT (albedo saturation and value both high), NRMWEAK/NRMHOT (normal scale off), STRETCH (p90 > 3),
##              TILE (> 12 repeats on >= 30 m² with no breakup), PLANE (single-sided plane, back culled)
var args := OS.get_cmdline_user_args()
var out := "user://mat362.tsv"
var gtime := 0.0
var mats := {}        # Material -> row dict
var skip_words := ["Player", "Vesk", "Dodger", "Enemy", "Bot", "Crowd", "Citizen", "Cutscene", "MovieSet", "Sign", "sign", "Hud", "Pickup", "Collect"]

func _physics_process(dt: float) -> void: gtime += dt

func _arg(k: String, d := "") -> String:
	for a in args:
		if a == k: return d
		if a.begins_with(k + "="): return a.substr(k.length() + 1)
	return d

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	out = _arg("--mat362-probe", out)
	if out == "": out = "user://mat362.tsv"
	if args.has("--mat362-no3d"): get_viewport().disable_3d = true
	var wait := float(_arg("--mat362-wait", "34"))
	while gtime < wait: await get_tree().physics_frame
	var t0 := Time.get_ticks_msec()
	var lvl: Node = Game.level
	for n in lvl.find_children("*", "GeometryInstance3D", true, false):
		if not (n is MeshInstance3D or n is MultiMeshInstance3D): continue
		if not n.is_visible_in_tree() or _skip(n): continue
		_take(n)
	_write()
	print("[mat362] %d materials -> %s (%d ms)" % [mats.size(), out, Time.get_ticks_msec() - t0])
	if not args.has("--mat362-stay"): get_tree().quit()

func _skip(n: Node) -> bool:
	var o := n
	while o and o != Game.level:
		if o is CharacterBody3D or o is Label3D: return true
		var nm := String(o.name)
		for w in skip_words:
			if nm.contains(w): return true
		var s: Script = o.get_script()
		if s:
			var p := s.resource_path.get_file()
			if p.contains("enemy") or p.contains("player") or p.contains("dodger") or p.contains("crowd") or p.contains("citizen") or p.contains("sign") or p.contains("cutscene"): return true
		o = o.get_parent()
	return false

func _take(n: GeometryInstance3D) -> void:
	var mesh: Mesh; var xfs: Array = []
	if n is MeshInstance3D:
		mesh = (n as MeshInstance3D).mesh
		xfs = [n.global_transform]
	else:
		var mm := (n as MultiMeshInstance3D).multimesh
		if mm == null: return
		mesh = mm.mesh
		var c := mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		for i in mini(c, 4000): xfs.append(n.global_transform * mm.get_instance_transform(i))
	if mesh == null or xfs.is_empty(): return
	for s in mesh.get_surface_count():
		var m: Material = n.material_override
		if m == null and n is MeshInstance3D: m = (n as MeshInstance3D).get_active_material(s)
		if m == null: m = mesh.surface_get_material(s)
		if m == null: continue
		var g := _geom(mesh, s, m)
		if g.is_empty(): continue
		var r: Dictionary = mats.get(m, {})
		if r.is_empty():
			r = {"inst": 0, "area": 0.0, "best": 0.0, "pos": Vector3.ZERO, "path": "", "px": [], "st": [], "rep": 0.0, "plane": false, "meshes": {}}
			mats[m] = r
		for xf: Transform3D in xfs:
			var sc := absf(xf.basis.determinant()) ** (2.0 / 3.0)
			var a: float = g.area * sc
			r.inst += 1; r.area += a
			if a > r.best:
				r.best = a; r.pos = xf * (g.center as Vector3); r.path = str(n.get_path()).right(64)
				r.rep = g.rep
		r.meshes[mesh] = true
		if g.px.size(): r.px.append_array(g.px); r.st.append_array(g.st)
		if g.plane: r.plane = true

## one surface: area, centre, texel density samples [px/m, weight], UV anisotropy samples, repeats, single plane?
var gcache := {}
func _geom(mesh: Mesh, s: int, m: Material) -> Dictionary:
	var key := [mesh, s]
	if gcache.has(key): return gcache[key]
	var arr := mesh.surface_get_arrays(s)
	if arr.is_empty() or arr[Mesh.ARRAY_VERTEX] == null: gcache[key] = {}; return {}
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if arr[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var nrm: PackedVector3Array = arr[Mesh.ARRAY_NORMAL] if arr[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	var tris := idx.size() / 3 if idx.size() else v.size() / 3
	var texw := _tex_size(m)
	var uvs := _uv_scale(m)
	var area := 0.0; var cen := Vector3.ZERO
	var px: Array = []; var st: Array = []
	var step := maxi(1, tris / 3000)
	var uvmin := Vector2(INF, INF); var uvmax := -uvmin
	var aabb := AABB()
	for t in range(0, tris):
		var i0 := idx[t * 3] if idx.size() else t * 3
		var i1 := idx[t * 3 + 1] if idx.size() else t * 3 + 1
		var i2 := idx[t * 3 + 2] if idx.size() else t * 3 + 2
		var p0 := v[i0]; var p1 := v[i1]; var p2 := v[i2]
		var e1 := p1 - p0; var e2 := p2 - p0
		var a := e1.cross(e2).length() * 0.5
		area += a; cen += (p0 + p1 + p2) / 3.0 * a
		if uv.size() and t % step == 0 and a > 1e-6:
			var u0 := uv[i0] * uvs; var u1 := uv[i1] * uvs; var u2 := uv[i2] * uvs
			uvmin = uvmin.min(u0).min(u1).min(u2); uvmax = uvmax.max(u0).max(u1).max(u2)
			if texw > 0:
				var d1 := u1 - u0; var d2 := u2 - u0
				var ua := absf(d1.x * d2.y - d1.y * d2.x) * 0.5
				if ua > 1e-9:
					px.append([sqrt(ua / a) * texw, a * step])
					# anisotropy: singular values of the 3D->UV map on this triangle
					var x := e1.normalized(); var nn := e1.cross(e2).normalized(); var y := nn.cross(x)
					var q1 := Vector2(e1.dot(x), e1.dot(y)); var q2 := Vector2(e2.dot(x), e2.dot(y))
					var det := q1.x * q2.y - q1.y * q2.x
					if absf(det) > 1e-9:
						# J = [d1 d2] * inv([q1 q2])
						var ia := Vector2(q2.y, -q1.y) / det; var ib := Vector2(-q2.x, q1.x) / det
						var j00 := d1.x * ia.x + d2.x * ia.y; var j01 := d1.x * ib.x + d2.x * ib.y
						var j10 := d1.y * ia.x + d2.y * ia.y; var j11 := d1.y * ib.x + d2.y * ib.y
						var tr := j00 * j00 + j01 * j01 + j10 * j10 + j11 * j11
						var dt := absf(j00 * j11 - j01 * j10)
						var disc := sqrt(maxf(tr * tr / 4.0 - dt * dt, 0.0))
						var s1 := sqrt(tr / 2.0 + disc); var s2 := sqrt(maxf(tr / 2.0 - disc, 1e-12))
						st.append([s1 / s2, a * step])
	if area <= 1e-6: gcache[key] = {}; return {}
	aabb = mesh.get_aabb()
	var plane := tris <= 4 and nrm.size() and aabb.size[aabb.get_shortest_axis_index()] < 0.001
	var rep := 0.0
	if uv.size() and uvmin.x < INF: rep = maxf(uvmax.x - uvmin.x, uvmax.y - uvmin.y)
	var g := {"area": area, "center": cen / area, "px": px, "st": st, "rep": rep, "plane": plane}
	gcache[key] = g
	return g

func _tex_size(m: Material) -> int:
	var t: Texture2D = null
	if m is BaseMaterial3D: t = (m as BaseMaterial3D).albedo_texture
	elif m is ShaderMaterial:
		for k in ["albedo_tex", "albedo", "texture_albedo", "tex", "main_tex"]:
			var x = (m as ShaderMaterial).get_shader_parameter(k)
			if x is Texture2D: t = x; break
	return t.get_width() if t else 0

func _uv_scale(m: Material) -> Vector2:
	if m is BaseMaterial3D: return Vector2((m as BaseMaterial3D).uv1_scale.x, (m as BaseMaterial3D).uv1_scale.y)
	if m is ShaderMaterial:
		var x = (m as ShaderMaterial).get_shader_parameter("uv_scale")
		if x is Vector2: return x
		if x is Vector3: return Vector2(x.x, x.y)
		if x is float: return Vector2(x, x)
	return Vector2.ONE

var tavg := {}
## average colour of a texture (sRGB), from a small mip
func _avg(t: Texture2D) -> Color:
	if t == null: return Color(1, 1, 1)
	if tavg.has(t): return tavg[t]
	var c := Color(1, 1, 1)
	var img := t.get_image()
	if img:
		if img.is_compressed(): img.decompress()
		img = img.duplicate(); img.resize(16, 16, Image.INTERPOLATE_BILINEAR)
		var acc := Vector3.ZERO
		for y in 16:
			for x in 16:
				var p := img.get_pixel(x, y); acc += Vector3(p.r, p.g, p.b)
		acc /= 256.0; c = Color(acc.x, acc.y, acc.z)
	tavg[t] = c
	return c

func _sig(sh: Shader) -> String:
	if sh == null: return "shader"
	var c := sh.code
	for k in [["paint_rough", "painted_steel*"], ["base_col", "kitbash*"], ["rough_v", "worn_surface*"], ["moss", "garden*"], ["render_mode unshaded", "unshaded_sh"], ["fog", "fog_sh"], ["cloud", "cloud_sh"]]:
		if c.contains(k[0]): return k[1]
	var l := c.find("\n// ")
	return "shader:" + (c.substr(l + 4, 24).replace("\t", " ").replace(" ", "_") if l >= 0 else str(c.length()))

static func lin(c: float) -> float: return c / 12.92 if c <= 0.04045 else pow((c + 0.055) / 1.055, 2.4)

func _wq(a: Array, q: float) -> float:
	if a.is_empty(): return -1.0
	a.sort_custom(func(x, y): return x[0] < y[0])
	var tot := 0.0
	for e in a: tot += e[1]
	var acc := 0.0
	for e in a:
		acc += e[1]
		if acc >= tot * q: return e[0]
	return a[-1][0]

func _write() -> void:
	var rows := PackedStringArray(["id\tkind\tinst\tarea\talb\tlum\tsat\ttex\trough\tmetal\tspec\tnrm\tuv\ttri\tdet\tcull\tvcol\temit\tpx_m\tstretch\trep\tflags\tpos\tpath\tres"])
	var list := mats.keys()
	list.sort_custom(func(a, b): return mats[a].area > mats[b].area)
	var id := 0
	for m: Material in list:
		var r: Dictionary = mats[m]
		var kind := "std"; var alb := Color(1, 1, 1); var tex := "-"; var rough := -1.0; var metal := -1.0; var spec := -1.0
		var nrm := "-"; var uv := "-"; var tri := "-"; var det := "-"; var cull := "-"; var vcol := "-"; var emit := "-"
		var flags: Array = []
		if m is BaseMaterial3D:
			var b := m as BaseMaterial3D
			var ta := _avg(b.albedo_texture)
			alb = Color(b.albedo_color.r * ta.r, b.albedo_color.g * ta.g, b.albedo_color.b * ta.b)    # what the surface averages to
			rough = b.roughness; metal = b.metallic; spec = b.metallic_specular
			if b.albedo_texture: tex = "%dx%d" % [b.albedo_texture.get_width(), b.albedo_texture.get_height()]
			if b.normal_enabled: nrm = "%.2f" % b.normal_scale
			uv = "%.2f,%.2f" % [b.uv1_scale.x, b.uv1_scale.y]
			tri = "y" if b.uv1_triplanar else "n"; det = "y" if b.detail_enabled else "n"
			cull = ["back", "front", "off"][b.cull_mode]; vcol = "y" if b.vertex_color_use_as_albedo else "n"
			if b.emission_enabled: emit = "%.1f" % (b.emission_energy_multiplier * b.emission.get_luminance())
			if b.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED: kind = "unshaded"
			elif b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: kind = "std_alpha"
			var plain := b.albedo_texture == null and not b.normal_enabled and not b.detail_enabled and b.roughness_texture == null and not b.vertex_color_use_as_albedo
			if kind == "std" and plain and not b.emission_enabled and metal < 0.2 and rough < 0.62 and r.area >= 2.0: flags.append("PLASTIC")
			if kind == "std" and plain and not b.emission_enabled and alb.get_luminance() > 0.12 and is_equal_approx(rough, 1.0) and metal == 0.0 and is_equal_approx(spec, 0.5) and r.area >= 2.0: flags.append("DEFAULT")
			if b.normal_enabled and b.normal_texture and (b.normal_scale < 0.3): flags.append("NRMWEAK")
			if b.normal_enabled and b.normal_scale > 3.0: flags.append("NRMHOT")
			if r.plane and b.cull_mode == BaseMaterial3D.CULL_BACK and kind != "unshaded": flags.append("PLANE")
			if b.albedo_texture and r.rep > 12.0 and r.area >= 30.0 and not b.detail_enabled and not b.uv1_triplanar: flags.append("TILE")
		elif m is ShaderMaterial:
			var sm := m as ShaderMaterial
			kind = sm.shader.resource_path.get_file().get_basename() if sm.shader and sm.shader.resource_path != "" else _sig(sm.shader)
			for k in ["paint", "base_col", "tint", "albedo", "albedo_color", "color", "base_color"]:
				var x = sm.get_shader_parameter(k)
				if x is Color: alb = x; break
				if x is Vector3: alb = Color(x.x, x.y, x.z); break
			for k in ["paint_rough", "rough_v", "roughness", "rough"]:
				var x = sm.get_shader_parameter(k)
				if x is float: rough = x; break
			for k in ["paint_metal", "metallic_v", "metal", "metallic"]:
				var x = sm.get_shader_parameter(k)
				if x is float: metal = x; break
		else:
			kind = m.get_class()
		var l := 0.2126 * lin(alb.r) + 0.7152 * lin(alb.g) + 0.0722 * lin(alb.b)
		if not kind.begins_with("unshaded") and emit == "-" and l > 0.62 and r.area >= 1.0: flags.append("BRIGHT")
		if not kind.begins_with("unshaded") and emit == "-" and alb.s > 0.85 and alb.v > 0.92 and r.area >= 1.0: flags.append("SAT")
		var pxm := _wq(r.px, 0.5); var st := _wq(r.st, 0.9)
		if st > 3.0 and r.area >= 1.0 and tri != "y": flags.append("STRETCH")       # triplanar ignores the UVs
		rows.append("%d\t%s\t%d\t%.1f\t%s\t%.2f\t%.2f\t%s\t%.2f\t%.2f\t%.2f\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%.0f\t%.1f\t%.1f\t%s\t%s\t%s\t%s" % [
			id, kind, r.inst, r.area, alb.to_html(false), l, alb.s, tex, rough, metal, spec, nrm, uv, tri, det, cull, vcol, emit,
			pxm, st, r.rep, ",".join(flags) if flags.size() else "-", r.pos.snapped(Vector3.ONE * 0.1), r.path, m.resource_path if m.resource_path != "" else "-"])
		id += 1
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_string("\n".join(rows) + "\n")
	f.close()
