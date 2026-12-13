extends Node
## spec346 test tool. `--spec346-census[=file]`: every material on level geometry with its gloss facts, then quit.
var args := OS.get_cmdline_user_args()

func _arg(k: String, d := "") -> String:
	for a in args:
		if a == k: return d
		if a.begins_with(k + "="): return a.substr(k.length() + 1)
	return d

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await get_tree().create_timer(20.0, true, false, true).timeout
	if _arg("--spec346-dump", "?") != "?": _dump(_arg("--spec346-dump", "/tmp/spec346_dump"))
	if _arg("--spec346-census", "?") != "?": _census(_arg("--spec346-census", "user://spec346_census.tsv"))

static func facts(m: Material) -> Dictionary:
	var d := {"kind": m.get_class(), "name": m.resource_name, "path": m.resource_path, "rough": -1.0, "metal": -1.0, "spec": -1.0, "normal": "", "rtex": "", "shader": "", "clearcoat": false}
	if m is BaseMaterial3D:
		var b := m as BaseMaterial3D
		d.rough = b.roughness; d.metal = b.metallic; d.spec = b.metallic_specular
		if b.normal_enabled and b.normal_texture: d.normal = b.normal_texture.resource_path
		if b.roughness_texture: d.rtex = b.roughness_texture.resource_path
		d.clearcoat = b.clearcoat_enabled
		if b.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED: d.kind = "unshaded"
	elif m is ShaderMaterial:
		var s := m as ShaderMaterial
		d.shader = s.shader.resource_path if s.shader else ""
		for p in ["roughness", "rough", "roughness_base", "gloss"]:
			var v = s.get_shader_parameter(p)
			if v is float: d.rough = v; break
		for p in ["metallic", "metal"]:
			var v = s.get_shader_parameter(p)
			if v is float: d.metal = v; break
		var nt = s.get_shader_parameter("normal_tex")
		if nt is Texture2D: d.normal = nt.resource_path
	return d

func _census(file: String) -> void:
	var by := {}
	var root := get_tree().current_scene
	for n in root.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if not g.is_visible_in_tree(): continue
		var mesh: Mesh = null
		if g is MeshInstance3D: mesh = (g as MeshInstance3D).mesh
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh: mesh = (g as MultiMeshInstance3D).multimesh.mesh
		if mesh == null: continue
		var inst := 1
		if g is MultiMeshInstance3D: inst = (g as MultiMeshInstance3D).multimesh.visible_instance_count if (g as MultiMeshInstance3D).multimesh.visible_instance_count >= 0 else (g as MultiMeshInstance3D).multimesh.instance_count
		var sz := g.get_aabb().size * g.global_basis.get_scale().abs()
		var area: float = (sz.x * sz.y + sz.y * sz.z + sz.x * sz.z) * 2.0 * inst
		for s in mesh.get_surface_count():
			var m: Material = g.material_override
			if m == null and g is MeshInstance3D: m = (g as MeshInstance3D).get_active_material(s)
			if m == null: m = mesh.surface_get_material(s)
			if m == null: continue
			var k := m.get_instance_id()
			if not by.has(k):
				var f := facts(m); f.n = 0; f.area = 0.0; f.where = str(g.get_path()).substr(0, 90)
				by[k] = f
			by[k].n += inst; by[k].area += area / mesh.get_surface_count()
	var f := FileAccess.open(file, FileAccess.WRITE)
	f.store_line("kind\trough\tmetal\tspec\tclearcoat\tn\tarea\tnormal\trtex\tshader\tname\tpath\twhere")
	var rows := by.values()
	rows.sort_custom(func(a, b): return a.area > b.area)
	for d in rows:
		f.store_line("%s\t%.2f\t%.2f\t%.2f\t%s\t%d\t%.0f\t%s\t%s\t%s\t%s\t%s\t%s" % [d.kind, d.rough, d.metal, d.spec, d.clearcoat, d.n, d.area, d.normal, d.rtex, d.shader, d.name, d.path, d.where])
	f.close()
	print("[spec346] census %d materials -> %s" % [rows.size(), file])
	get_tree().quit()

## `--spec346-dump=<dir>`: save the glossiest level materials (each on its biggest mesh), Vesk, a washer, the sky
## and the sun, for the Forward+ bench (spec346_bench.gd), which runs without the level.
const SHADERS := ["ground", "painted_steel", "kitbash", "worn_surface", "garden_surface", "arenafloor_ground", "hero_dome_glass"]

func _strip(n: Node, keep: Node) -> void:
	for c in n.get_children():
		if c is CollisionObject3D or c is CollisionShape3D or c is AudioStreamPlayer3D or c is GPUParticles3D or c is CPUParticles3D or c is Camera3D or c is SpringArm3D or c is Light3D:
			n.remove_child(c); c.free(); continue
		_strip(c, keep)
	if n.get_script(): n.set_script(null)
	if n != keep: n.owner = keep

func _pack(n: Node3D, file: String, at_origin := true) -> bool:
	var d := n.duplicate(0) as Node3D
	if d == null: return false
	if at_origin: d.transform = Transform3D(n.global_basis, Vector3.ZERO)
	_strip(d, d)
	d.visible = true
	var ps := PackedScene.new()
	var ok := ps.pack(d) == OK and ResourceSaver.save(ps, file) == OK
	d.free()
	return ok

func _dump(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	var root := get_tree().current_scene
	var uses := {}     # material id -> [material, area, biggest mesh, its size]
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var g := n as MeshInstance3D
		if not g.is_visible_in_tree() or g.mesh == null: continue
		var sz := g.get_aabb().size * g.global_basis.get_scale().abs()
		var a: float = sz.x * sz.z + sz.y * (sz.x + sz.z)
		if g.mesh.get_surface_count() > 6 or a > 4000.0: continue      # whole merged areas: too big for a bench
		for s in g.mesh.get_surface_count():
			var m := g.get_active_material(s)
			if m == null: continue
			var k := m.get_instance_id()
			if not uses.has(k): uses[k] = [m, 0.0, g, 0.0]
			uses[k][1] += a
			if a > uses[k][3]: uses[k][2] = g; uses[k][3] = a
	var pick := []
	var std := uses.values().filter(func(u): return u[0] is BaseMaterial3D and u[0].shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED and u[0].roughness < 0.35 and u[0].transparency == 0)
	std.sort_custom(func(a, b): return a[1] > b[1])
	for u in std.slice(0, 12): pick.append(["std", u])
	for sh in SHADERS:
		var l := uses.values().filter(func(u): return u[0] is ShaderMaterial and u[0].shader and String(u[0].shader.resource_path).get_file().get_basename() == sh)
		l.sort_custom(func(a, b): return a[1] > b[1])
		for u in l.slice(0, 2): pick.append([sh, u])
		if sh == "ground":
			var wet := l.filter(func(u): return float(u[0].get_shader_parameter("puddles") if u[0].get_shader_parameter("puddles") != null else 0.0) > 0.0)
			for u in wet.slice(0, 2): pick.append(["ground_wet", u])
		if sh == "painted_steel":
			var gl := l.duplicate(); gl.sort_custom(func(a, b): return float(a[0].get_shader_parameter("paint_rough") if a[0].get_shader_parameter("paint_rough") != null else 0.45) < float(b[0].get_shader_parameter("paint_rough") if b[0].get_shader_parameter("paint_rough") != null else 0.45))
			for u in gl.slice(0, 2): pick.append(["steel_gloss", u])
	var f := FileAccess.open(dir + "/list.tsv", FileAccess.WRITE)
	var i := 0
	for p in pick:
		var u: Array = p[1]
		var g: MeshInstance3D = u[2]
		var file := "%s/%02d_%s.scn" % [dir, i, p[0]]
		var ok := _pack(g, file)
		var fa := facts(u[0])
		f.store_line("%02d\t%s\t%s\t%.2f\t%.2f\t%s\t%s\t%s" % [i, p[0], ok, fa.rough, fa.metal, g.get_aabb().size * g.global_basis.get_scale().abs(), str(g.get_path()).right(70), fa.shader.get_file()])
		i += 1
	# characters and a washer pickup
	if Game.player:
		var vis := Node3D.new(); vis.name = "Vesk"
		for c in Game.player.get_children():
			if c is Node3D and not (c is CollisionObject3D or c is CollisionShape3D or c is Camera3D or c is SpringArm3D) and (c as Node3D).find_children("*", "MeshInstance3D", true, false).size() + (1 if c is MeshInstance3D else 0) > 0:
				vis.add_child(c.duplicate(0))
		vis.transform = Transform3D.IDENTITY
		root.add_child(vis)
		f.store_line("vesk\tvesk\t%s" % _pack(vis, dir + "/vesk.scn"))
		vis.queue_free()
	for w in root.find_children("washer_w1", "Node3D", true, false):
		f.store_line("washer\twasher\t%s" % _pack(w, dir + "/washer.scn")); break
	for we in root.find_children("*", "WorldEnvironment", true, false):
		ResourceSaver.save((we as WorldEnvironment).environment.duplicate(true), dir + "/env.res"); break
	for l in root.find_children("*", "DirectionalLight3D", true, false):
		var d := l as DirectionalLight3D
		if d.visible and d.shadow_enabled:
			f.store_line("sun\t%s\t%s\t%.3f\t%s" % [var_to_str(d.global_basis), var_to_str(d.light_color), d.light_energy, d.directional_shadow_max_distance]); break
	f.close()
	print("[spec346] dumped %d materials -> %s" % [pick.size(), dir])
	get_tree().quit()
