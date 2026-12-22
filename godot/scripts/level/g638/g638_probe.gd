extends Node
## g638 census (dev): `--g638-probe=<dir>` after `--g638-wait=s` (default 34: mat362's late pass is done), `--g638-dark` draws no 3D while
## waiting. Use xvfb + gl_compatibility + `--draw309-pc` (headless reads every MultiMesh instance as identity) and `--no-batch`.
## <dir>/mats.tsv has one row a material, <dir>/spots.tsv one row a surface of every piece (MultiMesh instances one by one).
## A ShaderMaterial's roughness, metal and colour are measured: the piece's own mesh is drawn small and alone with a copy of the shader
## that writes them out as colour. A StandardMaterial's are value x texture average.
## The same run with the newer pieces' `--no-<piece>` flags on gives the neighbours to compare with (see the report).
const Old := preload("res://scripts/level/mat362/mat362_probe.gd")
var dir := ""
var t := 0.0
var mats := {}                   # material instance id -> row
var order: Array = []            # [material, mesh, surface]
var old: Node

static func arg(k: String, d := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(k + "="): return a.substr(k.length() + 1)
	return d

func _physics_process(dt: float) -> void: t += dt

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	dir = arg("--g638-probe")
	DirAccess.make_dir_recursive_absolute(dir)
	if OS.get_cmdline_user_args().has("--g638-dark"): get_viewport().disable_3d = true
	while t < float(arg("--g638-wait", "34")): await get_tree().physics_frame
	get_tree().paused = true
	old = Old.new()
	var spots := PackedStringArray(["mat\tarea\tx\ty\tz\tvis\tcast\tscript\tmesh\tcrisp\tpath"])
	for n in Game.level.find_children("*", "GeometryInstance3D", true, false):
		if not (n is MeshInstance3D or n is MultiMeshInstance3D) or not n.is_visible_in_tree() or old._skip(n): continue
		_take(n, spots)
	_save("spots.tsv", spots); _mats()          # (values first, measured ones after)
	print("[g638] %d materials, %d spots" % [order.size(), spots.size() - 1])
	if not OS.get_cmdline_user_args().has("--g638-values"): _measure()
	_mats(); print("[g638] done")
	old.free()
	get_tree().quit()

func _save(f: String, l: PackedStringArray) -> void:
	var h := FileAccess.open(dir + "/" + f, FileAccess.WRITE); h.store_string("\n".join(l) + "\n"); h.close()

func _take(n: GeometryInstance3D, spots: PackedStringArray) -> void:
	var mesh: Mesh; var xfs: Array = []
	if n is MeshInstance3D: mesh = n.mesh; xfs = [n.global_transform]
	elif n.multimesh:
		mesh = n.multimesh.mesh
		var c: int = n.multimesh.visible_instance_count if n.multimesh.visible_instance_count >= 0 else n.multimesh.instance_count
		for i in mini(c, 400): xfs.append(n.global_transform * n.multimesh.get_instance_transform(i))
	if mesh == null or xfs.is_empty(): return
	var sc := ""; var q: Node = n
	while q and q != Game.level and sc == "":
		if q.get_script(): sc = String(q.get_script().resource_path).get_file()
		q = q.get_parent()
	for s in mesh.get_surface_count():
		var m: Material = n.material_override
		if m == null and n is MeshInstance3D: m = n.get_active_material(s)
		if m == null: m = mesh.surface_get_material(s)
		if m == null: continue
		var g: Dictionary = old._geom(mesh, s, m)
		if g.is_empty(): continue
		var id := m.get_instance_id()
		if not mats.has(id):
			mats[id] = {"n": order.size(), "area": 0.0, "inst": 0, "vcol": _vcol(mesh, s), "path": str(n.get_path()).right(90), "sc": sc, "mesh": _mname(mesh)}
			order.append([m, mesh, s])
		var cr := "-"
		if m is StandardMaterial3D:
			cr = preload("res://scripts/level/img496/img496.gd").pick(m, "/" + str(Game.level.get_path_to(n)))
			if cr == "": cr = "-"
			elif preload("res://scripts/level/img496/img496.gd").odd(m) != "": cr = "odd:" + cr
		for xf: Transform3D in xfs:
			var a: float = g.area * absf(xf.basis.determinant()) ** (2.0 / 3.0)
			mats[id].area += a; mats[id].inst += 1
			var p: Vector3 = xf * (g.center as Vector3)
			spots.append("%d\t%.3f\t%.1f\t%.1f\t%.1f\t%.0f\t%d\t%s\t%s\t%s\t%s" % [mats[id].n, a, p.x, p.y, p.z, n.visibility_range_end, n.cast_shadow, sc, _mname(mesh), cr, str(n.get_path()).trim_prefix("/root/Main/").right(90)])

func _mname(m: Mesh) -> String: return m.resource_path.get_file() if m.resource_path != "" else (m.resource_name if m.resource_name != "" else m.get_class())

## average vertex colour of a surface (numbers as stored), or "-"
func _vcol(mesh: Mesh, s: int) -> String:
	var arr := mesh.surface_get_arrays(s)
	if arr[Mesh.ARRAY_COLOR] == null: return "-"
	var a := Vector3.ZERO; var c: PackedColorArray = arr[Mesh.ARRAY_COLOR]
	if c.is_empty(): return "-"
	var st := maxi(1, c.size() / 200); var k := 0
	for i in range(0, c.size(), st): a += Vector3(c[i].r, c[i].g, c[i].b); k += 1
	a /= k
	return "%.3f,%.3f,%.3f" % [a.x, a.y, a.z]

const OUT := ["ALBEDO = vec3(ROUGHNESS, METALLIC, SPECULAR);", ""]
var _sh := {}
func _probe_shader(sh: Shader, k: int) -> Shader:
	var key := "%d:%d" % [sh.get_instance_id(), k]
	if _sh.has(key): return _sh[key]
	var c := sh.code
	var i := c.find("void fragment()"); var r: Shader = null
	if i >= 0 and c.contains("shader_type spatial"):
		var b := c.find("{", i); var d := 1; var j := b + 1
		while j < c.length() and d > 0:
			if c[j] == "{": d += 1
			elif c[j] == "}": d -= 1
			j += 1
		c = c.substr(0, j - 1) + "\n%s EMISSION = vec3(0.0);\n}" % OUT[k] + c.substr(j)
		var m := c.find("render_mode")
		if m >= 0:
			if not c.substr(m, c.find(";", m) - m).contains("unshaded"): c = c.substr(0, m) + "render_mode unshaded," + c.substr(m + 11)
		else:
			var e := c.find(";", c.find("shader_type")); c = c.substr(0, e + 1) + "\nrender_mode unshaded;\n" + c.substr(e + 1)
		r = Shader.new(); r.code = c
	_sh[key] = r
	return r

var _vp: RID; var _cam: RID; var _ins: RID; var _none: ShaderMaterial
func _measure() -> void:
	var R := RenderingServer
	for l in get_tree().root.find_children("*", "CanvasLayer", true, false): l.visible = false
	var sc := R.scenario_create(); _vp = R.viewport_create(); _cam = R.camera_create(); _ins = R.instance_create()
	R.viewport_set_size(_vp, 48, 48); R.viewport_set_active(_vp, true); R.viewport_set_update_mode(_vp, R.VIEWPORT_UPDATE_ALWAYS)
	R.viewport_set_transparent_background(_vp, true); R.viewport_set_scenario(_vp, sc); R.viewport_attach_camera(_vp, _cam)
	R.instance_set_scenario(_ins, sc)
	_none = ShaderMaterial.new(); _none.shader = Shader.new(); _none.shader.code = "shader_type spatial; render_mode unshaded; void fragment() { discard; }"
	# calibration: a written 0.25 / 0.5 / 0.75 must read back as itself
	var cm := ShaderMaterial.new(); cm.shader = Shader.new(); cm.shader.code = "shader_type spatial; render_mode unshaded; void fragment() { ALBEDO = vec3(0.25, 0.5, 0.75); }"
	print("[g638] calibration ", _shot(SphereMesh.new(), 0, cm))
	var k0 := 0
	for e in order:
		var m: Material = e[0]
		if not (m is ShaderMaterial) or m.shader == null: continue
		var r: Dictionary = mats[m.get_instance_id()]
		for k in 2:
			var sh := _probe_shader(m.shader, k)
			if sh == null: continue
			var pm := ShaderMaterial.new(); pm.shader = sh
			for u in m.shader.get_shader_uniform_list(): pm.set_shader_parameter(u.name, m.get_shader_parameter(u.name))
			r["m%d" % k] = _shot(e[1], e[2], pm)
		k0 += 1
		if k0 % 200 == 0: print("[g638] measured %d" % k0)

func _shot(mesh: Mesh, s: int, m: Material) -> Color:
	var R := RenderingServer
	R.instance_set_base(_ins, mesh.get_rid())
	for i in mesh.get_surface_count(): R.instance_set_surface_override_material(_ins, i, m.get_rid() if i == s else _none.get_rid())
	var ab := mesh.get_aabb(); var r := maxf(ab.size.length(), 0.05)
	var d := Vector3(0.6, 0.55, 0.7).normalized()
	R.camera_set_orthogonal(_cam, r, r * 0.01, r * 4.0)
	R.camera_set_transform(_cam, Transform3D(Basis.looking_at(-d), ab.get_center() + d * r * 1.5))
	R.force_draw(false, 0.016)
	var img := R.texture_2d_get(R.viewport_get_texture(_vp))
	var a := Vector3.ZERO; var n := 0
	for y in 48:
		for x in 48:
			var p := img.get_pixel(x, y)
			if p.a > 0.9: a += Vector3(p.r, p.g, p.b); n += 1
	if n == 0: return Color(-1, -1, -1)
	a /= n
	return Color(a.x, a.y, a.z)

func _tex_ch(t: Texture2D, ch: int) -> float:
	if t == null: return 1.0
	var c: Color = old._avg(t)
	return [c.r, c.g, c.b, 1.0, (c.r + c.g + c.b) / 3.0][ch]

func _mats() -> void:
	var rows := PackedStringArray(["n\tkind\tshader\tinst\tarea\talb\trough\tmetal\tspec\ttex\tnrm\trtex\tvcol\tvsrgb\tvavg\temit\talpha\tcull\tscript\tmesh\tpath\tres"])
	for e in order:
		var m: Material = e[0]; var r: Dictionary = mats[m.get_instance_id()]
		var k := "std"; var sh := "-"; var alb := Color(-1, -1, -1); var ro := -1.0; var me := -1.0; var sp := -1.0
		var tex := "-"; var nrm := "-"; var rt := "-"; var vc := "-"; var vs := "-"; var em := "-"; var al := "-"; var cu := "-"
		if m is BaseMaterial3D:
			var b := m as BaseMaterial3D
			var ta: Color = old._avg(b.albedo_texture)
			alb = b.albedo_color * ta
			ro = b.roughness * _tex_ch(b.roughness_texture, b.roughness_texture_channel); me = b.metallic * _tex_ch(b.metallic_texture, b.metallic_texture_channel); sp = b.metallic_specular
			if b is ORMMaterial3D: ro = _tex_ch(b.orm_texture, 1); me = _tex_ch(b.orm_texture, 2)
			tex = "-" if b.albedo_texture == null else str(b.albedo_texture.get_width()); nrm = "%.2f" % b.normal_scale if b.normal_enabled else "-"
			rt = "y" if b.roughness_texture else "-"
			vc = "y" if b.vertex_color_use_as_albedo else "-"; vs = "y" if b.vertex_color_is_srgb else "-"
			em = "%.2f" % (b.emission_energy_multiplier * b.emission.get_luminance()) if b.emission_enabled else "-"
			al = str(b.transparency) if b.transparency else "-"; cu = str(b.cull_mode)
			if b.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED: k = "unshaded"
		elif m is ShaderMaterial and m.shader:
			k = "shader"; var c: String = m.shader.code
			sh = m.shader.resource_path.get_file() if m.shader.resource_path != "" else "%s#%d" % [old._sig(m.shader), c.hash() % 100000]
			if c.contains("unshaded"): k = "sh_unshaded"
			if c.contains("ALPHA"): al = "y"
			if c.contains("EMISSION"): em = "y"
			if r.has("m0"): ro = r.m0.r; me = r.m0.g; sp = r.m0.b
			if r.has("m1"): alb = r.m1
			tex = "y" if c.contains("texture(") else "-"; nrm = "y" if c.contains("NORMAL") else "-"; vc = "y" if c.contains("COLOR") else "-"
		rows.append("\t".join([r.n, k, sh, r.inst, "%.2f" % r.area, "%.3f,%.3f,%.3f" % [alb.r, alb.g, alb.b], "%.3f" % ro, "%.3f" % me, "%.3f" % sp, tex, nrm, rt, vc, vs, r.vcol, em, al, cu, r.sc, r.mesh, r.path, m.resource_path if m.resource_path != "" else (m.resource_name if m.resource_name != "" else "-")].map(func(x): return str(x))))
	_save("mats.tsv", rows)
