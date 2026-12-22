extends Node
## img495 census (`--img495-probe=<file>`, `--img495-wait=<s>`, default 26): what the older image-quality passes don't
## reach. Run it headless, or under xvfb + gl_compatibility + `--draw309-pc` for the real multimesh transforms (headless
## only knows those that keep a "xforms" meta). One row per drawn mesh / multimesh:
##   mm      a line-like piece no thicker than 15 cm that nothing holds at a pixel (aa280 misses it), instances and the
##           distance at which it drops under 1 px on a 1080-line screen, against its draw range
##   nocast  opaque, lit pieces that don't cast, with how many of their instances are big enough to notice
##   blur    textured pieces: pixels per metre of the albedo texture (median over triangles)
var out := "user://img495.tsv"
var wait := 26.0
var t := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_viewport().disable_3d = true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--img495-probe="): out = a.substr(15)
		if a.begins_with("--img495-wait="): wait = float(a.substr(14))

func _physics_process(dt: float) -> void:
	t += dt
	if t < wait: return
	set_physics_process(false)
	_run()
	get_tree().quit()

static func xforms(g: GeometryInstance3D) -> Array:
	if not (g is MultiMeshInstance3D): return [g.global_transform]
	var mm := (g as MultiMeshInstance3D).multimesh
	if mm == null: return []
	if g.has_meta("xforms"): return (g.get_meta("xforms") as Array).map(func(x): return g.global_transform * x)
	var o := []
	for i in (mm.instance_count if mm.visible_instance_count < 0 else mm.visible_instance_count): o.append(g.global_transform * mm.get_instance_transform(i))
	return o

static func mesh_of(g: GeometryInstance3D) -> Mesh:
	if g is MeshInstance3D: return (g as MeshInstance3D).mesh
	if g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh: return (g as MultiMeshInstance3D).multimesh.mesh
	return null

static func mat_of(g: GeometryInstance3D, s: int) -> Material:
	if g.material_override: return g.material_override
	if g is MeshInstance3D: return (g as MeshInstance3D).get_active_material(s)
	return mesh_of(g).surface_get_material(s)

var _dens := {}
## uv length per local metre, median over up to 300 triangles, for a unit scale (sx, sy, sz applied)
func _density(m: Mesh, s: int, sc: Vector3) -> float:
	var arr := m.surface_get_arrays(s)
	if arr.is_empty() or arr[Mesh.ARRAY_TEX_UV] == null: return 0.0
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var n := (ix.size() if ix.size() else v.size()) / 3
	var l := []
	for k in range(0, n, maxi(1, n / 300)):
		var a := ix[k * 3] if ix.size() else k * 3; var b := ix[k * 3 + 1] if ix.size() else k * 3 + 1; var c := ix[k * 3 + 2] if ix.size() else k * 3 + 2
		var wa := ((v[b] - v[a]) * sc).cross((v[c] - v[a]) * sc).length()
		var ua := absf((uv[b] - uv[a]).cross(uv[c] - uv[a]))
		if wa > 1e-7 and ua > 1e-9: l.append(sqrt(ua / wa))
	if l.is_empty(): return 0.0
	l.sort()
	return l[l.size() / 2]

func _run() -> void:
	var f := FileAccess.open(out, FileAccess.WRITE)
	f.store_line("kind\tn\ta\tb\trange\tmesh\tmat\tpath")
	var held := {}
	var aa := Game.level.get_node_or_null("Aa280")
	if aa: for e in aa._lines: if is_instance_valid(e[0]): held[e[0].get_instance_id()] = true
	var tot := {"aa280_held": held.size()}
	for g: GeometryInstance3D in Game.level.find_children("*", "GeometryInstance3D", true, false):
		var m := mesh_of(g)
		if m == null or not g.is_visible_in_tree() or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
		var p := str(Game.level.get_path_to(g)).right(90)
		var xs := xforms(g)
		var ab := m.get_aabb()
		var mat := mat_of(g, 0)
		var mk: String = (mat.get_class() if not (mat is ShaderMaterial and mat.shader) else mat.shader.resource_path.get_file()) if mat else "-"
		var thin := 0; var tmin := 9.9; var big := 0; var area := 0.0; var scm := Vector3.ONE
		for x: Transform3D in xs:
			var sc := x.basis.get_scale().abs(); scm = sc
			var e := [ab.size.x * sc.x, ab.size.y * sc.y, ab.size.z * sc.z]; e.sort()
			if e[1] <= 0.15 and e[1] > 0.0 and e[2] >= e[1] * 8.0: thin += 1; tmin = minf(tmin, e[1])
			if e[1] >= 0.25 and e[2] >= 0.5: big += 1; area += e[1] * e[2]
		if thin and not held.has(g.get_instance_id()):
			var d := tmin * 1080.0 / (2.0 * tan(deg_to_rad(58.0) * 0.5))
			f.store_line("mm\t%d\t%.3f\t%.0f\t%.0f\t%s\t%s\t%s" % [thin, tmin, d, g.visibility_range_end, m.get_class(), mk, p])
			tot[g.get_class() + "_thin_unheld"] = int(tot.get(g.get_class() + "_thin_unheld", 0)) + thin
		if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and big and g.get_node_or_null("P222Shadow") == null:
			var lit: bool = not (mat is BaseMaterial3D and (mat.transparency != 0 or mat.shading_mode == 0)) and not (mat is ShaderMaterial and mat.shader and (mat.shader.code.contains("unshaded") or mat.shader.code.contains("ALPHA =")))
			if lit: f.store_line("nocast\t%d\t%d\t%.0f\t%.0f\t%s\t%s\t%s" % [xs.size(), big, area, g.visibility_range_end, m.get_class(), mk, p])
		var tex: Texture2D = mat.albedo_texture if mat is BaseMaterial3D else null
		if tex and xs.size() and m.get_surface_count():
			var bm := mat as BaseMaterial3D
			var dn: float
			if bm.uv1_triplanar: dn = bm.uv1_scale.x
			else: dn = _density(m, 0, scm) * sqrt(absf(bm.uv1_scale.x * bm.uv1_scale.y))
			if dn > 0.0: f.store_line("blur\t%d\t%.0f\t%.0f\t%.0f\t%s\t%s\t%s" % [xs.size(), dn * sqrt(float(tex.get_width() * tex.get_height())), area, g.visibility_range_end, "%dx%d" % [tex.get_width(), tex.get_height()], tex.resource_path.get_file() if tex.resource_path else "(code)", p])
	_views()
	f.close()
	print("[img495] probe %s -> %s" % [tot, out])

## camera places for env361_shots.gd (`name x y z tx ty tz`) that see the new shadow casters from their sunny side
func _views() -> void:
	var vf := FileAccess.open(out + ".views", FileAccess.WRITE)
	var sun := Vector3(0.4330127, 0.5, -0.75)
	var space := Game.level.get_world_3d().direct_space_state
	for mi in Game.level.find_children("Img495Shadow*", "MultiMeshInstance3D", true, false):
		var ab: AABB = mi.multimesh.mesh.get_aabb()
		var best := []
		for x: Transform3D in mi.get_meta("xforms"):
			var c: Vector3 = x * ab.get_center()
			var near := 0
			for y: Transform3D in mi.get_meta("xforms"): if y.origin.distance_to(x.origin) < 4.0: near += 1
			for a in 12:
				var d := Vector3(cos(a * TAU / 12.0), 0.25, sin(a * TAU / 12.0)).normalized()
				if d.dot(sun) < 0.25: continue
				var o := c + d * 0.7
				if not space.intersect_ray(PhysicsRayQueryParameters3D.create(o, c + d * 7.0)).is_empty(): continue
				if not space.intersect_ray(PhysicsRayQueryParameters3D.create(c + sun * 0.7, c + sun * 60.0)).is_empty(): continue
				best.append([near + ab.size.length() * x.basis.get_scale().length() * 2.0, c + d * 6.5, c]); break
		best.sort_custom(func(p, q): return p[0] > q[0])
		if best.size(): vf.store_line("%s_%d %.2f %.2f %.2f %.2f %.2f %.2f" % [mi.get_parent().name, mi.get_index(), best[0][1].x, best[0][1].y, best[0][1].z, best[0][2].x, best[0][2].y, best[0][2].z])
	vf.close()
