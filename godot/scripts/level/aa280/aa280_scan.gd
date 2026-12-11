extends Node
## aa280 scan (`--aa280-scan`, with --no-title --no-bots --no-cutscenes --no-capture): after the level settles, lists
## what can shimmer or ghost under TAA + 2x MSAA on PC, then quits:
##   LINE   thin line-like geometry (two short sides, one long: cables, rails, bars, ropes, masts) grouped by name,
##          with its thickness and how many pixels wide it draws at 1080p from the nearest story-route camera
##          (zone centres, 3.2 m up, the game's fov) and at 40 m
##   CUT    alpha-cut materials (leaf/grass cards, grates, fences): whether their edges get alpha-to-coverage
##   WIND   shaders that move vertices with TIME (no motion vectors for that motion: TAA can smear it)
##   FX     particle systems drawn with transparent materials (no motion vectors: TAA trails)
const AA := preload("res://scripts/level/aa280/aa280.gd")
var t := 0.0
var done := false
var route: Array = []
var fov := 70.0
var lines := {}
var cuts := {}
var winds := {}
var fx := {}

func _process(dt: float) -> void:
	t += dt
	if done or t < 8.0: return
	done = true
	var gc := get_viewport().get_camera_3d()
	if gc: fov = gc.fov
	for z in Game.level.zones:
		var r: Rect2 = z.rect
		route.append(Vector3(r.get_center().x, float(z.get("y", 0.0)) + 3.2, r.get_center().y))
	_walk(get_tree().current_scene)
	_print()
	var a := get_parent().get_node_or_null("Aa280")
	if a:
		var grown := 0; var mx := 1.0
		for e in a._lines:
			if is_instance_valid(e[0]):
				var f: float = (e[0].scale / (e[1] as Vector3)).length() / sqrt(3.0)
				if f > 1.01: grown += 1
				mx = maxf(mx, (e[0].scale / (e[1] as Vector3)).x if (e[2] as Vector3).x > 0.5 else (e[0].scale / (e[1] as Vector3)).y)
		print("[aa280] fix: cut-out shaders patched %d; thin pieces held at %.1f px min: %d (grown from this camera now: %d, max x%.1f)" % [a.patched, a.MIN_PX, a._lines.size(), grown, mx])
	else: print("[aa280] fix: off")
	for path in ["res://shaders/leaf_clump.gdshader", "res://shaders/grass_tuft.gdshader", "res://shaders/lawn_hd.gdshader"]:
		print("[aa280] %s alpha_to_coverage %s" % [path.get_file(), (load(path) as Shader).code.contains("alpha_to_coverage")])
	get_tree().quit()

func _walk(n: Node) -> void:
	if n is GeometryInstance3D and n.is_visible_in_tree(): _geo(n)
	for c in n.get_children(): _walk(c)

func _key(n: Node) -> String:
	var s := String(n.name)
	var r := RegEx.create_from_string("[0-9@_]+$")
	s = r.sub(s, "")
	return String(n.get_parent().name).left(18) + "/" + s.left(24)

func _mats(g: GeometryInstance3D) -> Array:
	var out := []
	if g.material_override: out.append(g.material_override)
	var mesh: Mesh = null
	if g is MeshInstance3D: mesh = g.mesh
	elif g is MultiMeshInstance3D and g.multimesh: mesh = g.multimesh.mesh
	if mesh:
		for i in mesh.get_surface_count():
			var m: Material = g.get_surface_override_material(i) if g is MeshInstance3D else null
			if m == null: m = mesh.surface_get_material(i)
			if m: out.append(m)
	return out

func _px(th: float, d: float) -> float:
	return th / (2.0 * maxf(d, 0.1) * tan(deg_to_rad(fov) * 0.5)) * 1080.0

func _geo(g: GeometryInstance3D) -> void:
	if g is GPUParticles3D or g is CPUParticles3D:
		var k := _key(g)
		var tr := false
		var dm: Material = g.material_override
		if g is GPUParticles3D and dm == null and g.draw_pass_1: dm = g.draw_pass_1.surface_get_material(0)
		if g is CPUParticles3D and dm == null and g.mesh: dm = g.mesh.surface_get_material(0)
		if dm is BaseMaterial3D: tr = dm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
		elif dm is ShaderMaterial and dm.shader: tr = dm.shader.code.contains("ALPHA")
		if not fx.has(k): fx[k] = {n = 0, tr = tr}
		fx[k].n += 1
		return
	var inst := 1
	var mesh: Mesh = null
	var xf := g.global_transform
	if g is MeshInstance3D: mesh = g.mesh
	elif g is MultiMeshInstance3D and g.multimesh and g.multimesh.mesh:
		mesh = g.multimesh.mesh; inst = g.multimesh.visible_instance_count if g.multimesh.visible_instance_count >= 0 else g.multimesh.instance_count
		if g.multimesh.instance_count > 0: xf = xf * g.multimesh.get_instance_transform(0)
	for m in _mats(g):
		var cut: String = ""
		if m is BaseMaterial3D and m.transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, BaseMaterial3D.TRANSPARENCY_ALPHA_HASH]:
			cut = "std a2c" if m.alpha_antialiasing_mode != BaseMaterial3D.ALPHA_ANTIALIASING_OFF else "std NO a2c"
		elif m is ShaderMaterial and m.shader:
			var code: String = m.shader.code
			if code.contains("ALPHA_SCISSOR_THRESHOLD") or code.contains("ALPHA_HASH_SCALE"):
				cut = ("shader a2c " if code.contains("alpha_to_coverage") else "shader NO a2c ") + m.shader.resource_path.get_file()
			var vi := code.find("void vertex()")
			if vi >= 0:
				var fi := code.find("void fragment()")
				var vbody: String = code.substr(vi, (fi - vi) if fi > vi else -1)
				if vbody.contains("TIME"):
					var wk: String = m.shader.resource_path.get_file() if m.shader.resource_path != "" else "inline:" + _key(g)
					if not winds.has(wk): winds[wk] = {n = 0, inst = 0}
					winds[wk].n += 1; winds[wk].inst += inst
		if cut != "":
			if not cuts.has(cut): cuts[cut] = {n = 0, inst = 0, ex = _key(g)}
			cuts[cut].n += 1; cuts[cut].inst += inst
	if mesh == null: return
	var vend: float = g.visibility_range_end if g.visibility_range_end > 0.0 else 0.0
	if mesh is ArrayMesh:
		var tr := AA.tube_r(mesh)
		if tr > 0.0:
			var sc0 := xf.basis.get_scale()
			_line(g, 2.0 * tr * minf(sc0.x, minf(sc0.y, sc0.z)), mesh.get_aabb().size.length(), xf * mesh.get_aabb().get_center(), inst, vend, "tube")
		return
	var ab := mesh.get_aabb()
	var sc := xf.basis.get_scale()
	var e := [absf(ab.size.x * sc.x), absf(ab.size.y * sc.y), absf(ab.size.z * sc.z)]
	e.sort()
	var th: float = e[1]
	if th <= 0.0 or th > 0.15 or e[2] < th * 8.0: return
	_line(g, th, e[2], xf * ab.get_center(), inst, vend, mesh.get_class())

func _line(g: GeometryInstance3D, th: float, ln: float, c: Vector3, inst: int, vend: float, ty: String) -> void:
	var d := 1e9
	for p in route: d = minf(d, (p as Vector3).distance_to(c))
	var k := _key(g)
	if not lines.has(k): lines[k] = {n = 0, inst = 0, th = 0.0, d = 1e9, len = 0.0, mm = g is MultiMeshInstance3D, ty = ty, vend = 0.0, sh = ""}
	var L: Dictionary = lines[k]
	L.n += 1; L.inst += inst; L.th = maxf(L.th, th); L.d = minf(L.d, d); L.len = maxf(L.len, ln); L.vend = maxf(L.vend, vend)
	var ms := _mats(g)
	if not ms.is_empty(): L.sh = ms[0].get_class().replace("Material3D", "").replace("Material", "")

func _print() -> void:
	var ks := lines.keys()
	ks.sort_custom(func(a, b): return lines[a].inst > lines[b].inst)
	var tot := 0
	for k in ks:
		var L: Dictionary = lines[k]
		tot += L.inst
		var far: float = L.vend if L.vend > 0.0 else 150.0
		print("[aa280] LINE %-44s nodes %4d inst %6d %s%-12s %-8s thick %.3f m len %5.1f m  nearest route %5.1f m -> %.1f px, at 40 m %.2f px, 1 px at %3.0f m, drawn to %s" % [k, L.n, L.inst, "mm " if L.mm else "", L.ty, L.sh, L.th, L.len, L.d, _px(L.th, L.d), _px(L.th, 40.0), AA.one_px_at(L.th, fov), ("%.0f m" % L.vend) if L.vend > 0.0 else "any range"])
	print("[aa280] LINE total %d groups, %d pieces" % [ks.size(), tot])
	for k in cuts: print("[aa280] CUT %-46s nodes %4d inst %6d e.g. %s" % [k, cuts[k].n, cuts[k].inst, cuts[k].ex])
	for k in winds: print("[aa280] WIND %-45s nodes %4d inst %6d" % [k, winds[k].n, winds[k].inst])
	for k in fx: print("[aa280] FX %-47s systems %3d transparent %s" % [k, fx[k].n, fx[k].tr])
