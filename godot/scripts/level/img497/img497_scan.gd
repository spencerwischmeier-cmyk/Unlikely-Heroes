extends Node
## img497 scan (`--img497-scan`): aa280's scan for the layers it can't see into. aa280_scan reads one size per MultiMesh and
## runs before the late layers are up; this one waits, then reads every instance of the far city, the far sky and the
## litter: how many pixels wide it draws on a 1080-line screen from the nearest zone centre, whether it moves in a way TAA
## gets no motion for, and how often scripts move it.
const HOSTS := ["Atmos495High", "Atmos495Flock", "Atmos495Smoke", "Atmos496", "Env402_sky", "Air496", "Atmos497"]
var L
var t := 0.0
var wait := 10          # frames after pop222 is done, for the line passes
var route: Array = []
var k := 1.0

func _process(dt: float) -> void:
	t += dt
	var p222 := L.get_node_or_null("Pop222") as Node
	if t < 8.0 or (p222 and p222.is_processing()): return
	if wait > 0: wait -= 1; return
	set_process(false)
	var cam := get_viewport().get_camera_3d()
	k = 1080.0 / (2.0 * tan(deg_to_rad(cam.fov if cam else 70.0) * 0.5))
	for z in Game.level.zones:
		var r: Rect2 = z.rect
		route.append(Vector3(r.get_center().x, float(z.get("y", 0.0)) + 3.2, r.get_center().y))
	print("[img497] fov %.1f, %.0f px per metre at 1 m, %d route points" % [cam.fov if cam else 70.0, k, route.size()])
	_walk(L, false)
	for key in others: print("[img497] not held: %5d thin pieces, nearest %3.0f m, thinnest %.3f m: %s" % (others[key] + [key]))
	get_tree().quit()

func _walk(n: Node, inside: bool) -> void:
	for h in HOSTS: if String(n.name).begins_with(h): inside = true
	if inside and n is GeometryInstance3D: _one(n)
	elif not inside and n is MultiMeshInstance3D: _other(n)
	for c in n.get_children(): _walk(c, inside)

## thin line-like batched pieces elsewhere in the level that neither line pass holds a pixel wide, by material
var others := {}
func _other(g: MultiMeshInstance3D) -> void:
	if g.multimesh == null or g.multimesh.mesh == null or not g.is_visible_in_tree() or _held(g) or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: return
	var mesh := g.multimesh.mesh
	if not (mesh is BoxMesh or mesh is CylinderMesh or mesh is CapsuleMesh): return
	var n: int = preload("res://scripts/level/img495/img495.gd")._thin(g, mesh.get_aabb())
	if n == 0: return
	var m: Material = g.material_override if g.material_override else mesh.surface_get_material(0)
	var key := "none"
	if m is ShaderMaterial: key = m.shader.resource_path.get_file() if m.shader.resource_path != "" else "inline " + m.shader.code.left(400).replace("\n", " ").left(140)
	elif m is StandardMaterial3D: key = "standard: albedo %s normal %s trans %d emis %s cull %d unshaded %s" % [m.albedo_texture != null, m.normal_enabled, m.transparency, m.emission_enabled, m.cull_mode, m.shading_mode == 0]
	key += " e.g. " + String(g.get_parent().name)
	if not others.has(key): others[key] = [0, 1e9, 1e9]
	var o: Array = others[key]
	o[0] += n
	for i in g.multimesh.instance_count:
		var w := g.global_transform * g.multimesh.get_instance_transform(i)
		for p: Vector3 in route: o[1] = minf(o[1], p.distance_to(w.origin))
		var e := [w.basis.x.length(), w.basis.y.length(), w.basis.z.length()]; e.sort(); o[2] = minf(o[2], e[1])

func _one(g: GeometryInstance3D) -> void:
	var mesh: Mesh = null
	var xs: Array = []
	if g is MultiMeshInstance3D and g.multimesh and g.multimesh.mesh:
		var mm: MultiMesh = g.multimesh
		mesh = mm.mesh
		if g.has_meta("xforms"): xs = g.get_meta("xforms")
		else: for i in mm.instance_count: xs.append(mm.get_instance_transform(i))
	elif g is MeshInstance3D and g.mesh: mesh = g.mesh; xs = [Transform3D()]
	var mat: Material = g.material_override
	if mat == null and mesh and mesh.get_surface_count() > 0: mat = mesh.surface_get_material(0)
	var kind := "opaque"
	if mat is BaseMaterial3D: kind = ["opaque", "see-through", "cut", "hash", "prepass"][mat.transparency]
	elif mat is ShaderMaterial and mat.shader:
		kind = ("see-through" if mat.shader.code.contains("ALPHA") else "opaque") + (" moves in the shader" if mat.shader.code.contains("TIME") else "")
	if xs.is_empty(): print("[img497] %-40s %s %s" % [g.get_parent().name + "/" + g.name, g.get_class(), kind]); return
	var ab := mesh.get_aabb()
	var gx := g.global_transform
	var under := 0; var lines := 0; var px := []; var far := []; var gone := 0
	for x: Transform3D in xs:
		var w := gx * x
		var e := [ab.size.x * w.basis.x.length(), ab.size.y * w.basis.y.length(), ab.size.z * w.basis.z.length()]; e.sort()
		if e[2] <= 0.0: gone += 1; continue
		var d := 1e9
		for p: Vector3 in route: d = minf(d, p.distance_to(w * ab.get_center()))
		var thin: float = e[1] if mesh is CylinderMesh else (e[0] if e[0] > 0.0 else e[1])
		px.append(thin * k / d); far.append(d)
		if px[-1] < 1.0: under += 1
		if e[1] <= 0.15 and e[2] >= e[1] * 8.0: lines += 1
	px.sort(); far.sort()
	if px.is_empty(): print("[img497] %-40s nothing out (%d)" % [g.name, gone]); return
	print("[img497] %-44s %-34s %4d pieces, %4d under a pixel, %4d line-like; thinnest side %.2f / %.2f / %.2f px; %.0f to %.0f m; own line shader %s" % [String(g.get_parent().name).left(20) + "/" + String(g.name).left(22), kind, px.size(), under, lines, px[0], px[px.size() / 2], px[-1], far[0], far[-1], _held(g)])

func _held(g: Node) -> bool:
	for n in ["Img495", "Img497"]:
		var i := L.get_node_or_null(n) as Node
		if i and (i.taken as Dictionary).has(g.get_instance_id()): return true
	return false
