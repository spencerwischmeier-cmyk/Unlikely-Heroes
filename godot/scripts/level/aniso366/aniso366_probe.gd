extends Node
## aniso366 census: `--aniso366-probe[=file]` after `--aniso366-wait=s` (default 34), `--aniso366-no3d` while waiting.
## Run it under xvfb + gl_compatibility + `--draw309-pc` (PC materials, real multimesh transforms) or headless.
## One row per (material, texture slot) on level 1's own meshes (Vesk, bots, crowds, Dodger, cutscene sets, signs left
## out), plus the viewport's filtering state:
##   filter     the sampler filter that texture is read with: a StandardMaterial's texture_filter, or a shader
##              uniform's filter hint ("default" = no hint = linear + mipmaps, no anisotropy)
##   mips       the texture has mipmaps (y/n); fmt = image format; size
##   area       world m² (one side) the material covers;  floor = share of that area facing up (|n.y| > 0.7)
##   flags      NOANISO (a mipmapped repeat texture on >= 4 m² read without anisotropy: blurs at grazing angles),
##              NOMIPS (no mipmaps on a texture that is minified: shimmers/moiré at distance), NEAREST
var args := OS.get_cmdline_user_args()
var out := "user://aniso366.tsv"
var gtime := 0.0
var rows: Dictionary = {}     # [material, slot] -> row
var tinfo := {}
var skip_words := ["Player", "Vesk", "Dodger", "Enemy", "Bot", "Crowd", "Citizen", "Cutscene", "MovieSet", "Sign", "sign", "Hud", "Pickup", "Collect"]
const STD_SLOTS := ["albedo_texture", "normal_texture", "roughness_texture", "metallic_texture", "orm_texture", "emission_texture", "detail_albedo", "detail_normal", "detail_mask", "ao_texture", "heightmap_texture"]

func _physics_process(dt: float) -> void: gtime += dt

func _arg(k: String, d := "") -> String:
	for a in args:
		if a == k: return d
		if a.begins_with(k + "="): return a.substr(k.length() + 1)
	return d

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	out = _arg("--aniso366-probe", out)
	if out == "": out = "user://aniso366.tsv"
	if args.has("--aniso366-no3d"): get_viewport().disable_3d = true
	var wait := float(_arg("--aniso366-wait", "34"))
	while gtime < wait: await get_tree().physics_frame
	for n in Game.level.find_children("*", "GeometryInstance3D", true, false):
		if not (n is MeshInstance3D or n is MultiMeshInstance3D): continue
		if not n.is_visible_in_tree() or _skip(n): continue
		_take(n)
	_write()
	if not args.has("--aniso366-stay"): get_tree().quit()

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

var gcache := {}
func _geom(mesh: Mesh, s: int) -> Array:
	var key := [mesh, s]
	if gcache.has(key): return gcache[key]
	var arr := mesh.surface_get_arrays(s)
	var area := 0.0; var up := 0.0
	if arr.size() and arr[Mesh.ARRAY_VERTEX] != null:
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var tris := idx.size() / 3 if idx.size() else v.size() / 3
		for t in tris:
			var a := v[idx[t * 3]] if idx.size() else v[t * 3]
			var b := v[idx[t * 3 + 1]] if idx.size() else v[t * 3 + 1]
			var c := v[idx[t * 3 + 2]] if idx.size() else v[t * 3 + 2]
			var cr := (b - a).cross(c - a)
			var ar := cr.length() * 0.5
			area += ar
			if ar > 0.0 and absf(cr.normalized().y) > 0.7: up += ar
	gcache[key] = [area, up]
	return gcache[key]

func _take(n: GeometryInstance3D) -> void:
	var mesh: Mesh; var count := 1; var xf: Transform3D = n.global_transform
	if n is MeshInstance3D: mesh = (n as MeshInstance3D).mesh
	else:
		var mm := (n as MultiMeshInstance3D).multimesh
		if mm == null: return
		mesh = mm.mesh; count = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		if count > 0: xf = n.global_transform * mm.get_instance_transform(0)
	if mesh == null: return
	var sc := absf(xf.basis.determinant()) ** (2.0 / 3.0)
	for s in mesh.get_surface_count():
		var m: Material = n.material_override
		if m == null and n is MeshInstance3D: m = (n as MeshInstance3D).get_active_material(s)
		if m == null: m = mesh.surface_get_material(s)
		if m == null: continue
		var g := _geom(mesh, s)
		for slot in _slots(m):
			var key := [m, slot[0]]
			var r: Dictionary = rows.get(key, {})
			if r.is_empty():
				r = {"tex": slot[1], "filter": slot[2], "area": 0.0, "up": 0.0, "inst": 0, "pos": xf.origin, "path": str(n.get_path()).right(60), "best": 0.0,
					"kind": m.get_class() if not (m is ShaderMaterial) else ((m as ShaderMaterial).shader.resource_path.get_file() if (m as ShaderMaterial).shader else "shader"), "slot": slot[0]}
				rows[key] = r
			var a: float = g[0] * sc * count
			r.area += a; r.up += g[1] * sc * count; r.inst += count
			if a > r.best: r.best = a; r.pos = xf * mesh.get_aabb().get_center(); r.path = str(n.get_path()).right(60)

## [slot name, texture, filter name] for each texture the material reads
func _slots(m: Material) -> Array:
	var res: Array = []
	if m is BaseMaterial3D:
		var b := m as BaseMaterial3D
		var f: String = ["nearest", "linear", "nearest_mip", "linear_mip", "nearest_mip_aniso", "linear_mip_aniso"][b.texture_filter]
		for k in STD_SLOTS:
			var t = b.get(k)
			if t is Texture2D: res.append([k, t, f])
	elif m is ShaderMaterial and (m as ShaderMaterial).shader:
		var sm := m as ShaderMaterial
		var code := sm.shader.code
		for u in sm.shader.get_shader_uniform_list():
			var t = sm.get_shader_parameter(u.name)
			if not (t is Texture2D or t is Texture2DArray): continue
			var f := "default"
			var i := code.find(" " + String(u.name) + " :")
			if i < 0: i = code.find(" " + String(u.name) + ":")
			if i >= 0:
				var line := code.substr(i, code.find(";", i) - i)
				for h in ["filter_linear_mipmap_anisotropic", "filter_nearest_mipmap_anisotropic", "filter_linear_mipmap", "filter_nearest_mipmap", "filter_linear", "filter_nearest"]:
					if line.contains(h): f = h.replace("filter_", "").replace("mipmap", "mip").replace("anisotropic", "aniso"); break
			res.append([String(u.name), t, f])
	return res

func _tex(t: Texture) -> Array:
	if tinfo.has(t): return tinfo[t]
	var img: Image = null
	if t is Texture2D: img = (t as Texture2D).get_image()
	elif t is Texture2DArray: img = (t as Texture2DArray).get_layer_data(0)
	var r := ["?", "?", "?"]
	if img: r = ["y" if img.has_mipmaps() else "n", str(img.get_format()), "%dx%d" % [img.get_width(), img.get_height()]]
	tinfo[t] = r
	return r

func _write() -> void:
	var vp := get_viewport()
	var lines := PackedStringArray(["# viewport aniso=%d mip_bias=%.2f taa=%s msaa=%d scale3d=%.2f method=%s" % [vp.anisotropic_filtering_level, vp.texture_mipmap_bias, vp.use_taa, vp.msaa_3d, vp.scaling_3d_scale, RenderingServer.get_current_rendering_method()],
		"id\tkind\tslot\tfilter\tmips\tfmt\tsize\tinst\tarea\tfloor\tflags\tpos\tpath\ttex"])
	var keys := rows.keys()
	keys.sort_custom(func(a, b): return rows[a].area > rows[b].area)
	var id := 0
	for k in keys:
		var r: Dictionary = rows[k]
		var ti := _tex(r.tex)
		var flags: Array = []
		var f: String = r.filter
		if ti[0] == "y" and not f.contains("aniso") and not f.begins_with("nearest") and r.area >= 4.0: flags.append("NOANISO")
		if ti[0] == "n" and r.area >= 1.0: flags.append("NOMIPS")
		if f.begins_with("nearest"): flags.append("NEAREST")
		lines.append("%d\t%s\t%s\t%s\t%s\t%s\t%s\t%d\t%.1f\t%.2f\t%s\t%s\t%s\t%s" % [id, r.kind, r.slot, f, ti[0], ti[1], ti[2], r.inst, r.area, r.up / maxf(r.area, 0.001),
			",".join(flags) if flags.size() else "-", (r.pos as Vector3).snapped(Vector3.ONE * 0.1), r.path, r.tex.resource_path if r.tex.resource_path != "" else "-"])
		id += 1
	var fa := FileAccess.open(out, FileAccess.WRITE); fa.store_string("\n".join(lines) + "\n"); fa.close()
	print("[aniso366] %d texture slots -> %s" % [rows.size(), out])
