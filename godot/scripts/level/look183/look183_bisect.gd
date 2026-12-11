extends Node
## dev only: `--look183-bisect=job@job...`, job = `spot;x0,y0,x1,y1;colour[;tol]`. Puts the audit168 camera at the named spot
## (its waypoint and heading tables), counts pixels in the screen rect that match the colour (hex, or `dark` = luminance < 0.09),
## then hides groups of scene nodes (halving, then down the tree) to find the node that draws them. Writes /tmp/look183_bisect.txt.
const A := preload("res://scripts/level/audit168/audit168_shots.gd")
const Spread := preload("res://scripts/level/layout/spread.gd")
var _f: FileAccess
var cam: Camera3D
var rect: Rect2i
var col := Color.BLACK
var dark := true
var tol := 0.08
func _out(t: String) -> void:
	_f.store_line(t); _f.flush()
func _count() -> int:
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im := get_viewport().get_texture().get_image()
	var n := 0
	for y in range(rect.position.y, rect.end.y, 2):
		for x in range(rect.position.x, rect.end.x, 2):
			var c := im.get_pixel(x, y)
			if dark:
				if c.get_luminance() < 0.09: n += 1
			elif absf(c.r - col.r) + absf(c.g - col.g) + absf(c.b - col.b) < tol * 3.0: n += 1
	return n
func _vis(nodes: Array, v: bool) -> void:
	for nd in nodes:
		if is_instance_valid(nd): (nd as Node3D).visible = v
func _floor_y(x: float, y: float, z: float) -> float:
	var sp: PhysicsDirectSpaceState3D = (get_parent() as Node3D).get_world_3d().direct_space_state
	var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, y + 3.0, z), Vector3(x, y - 6.0, z)))
	return h.position.y if not h.is_empty() else y
func _ready() -> void:
	_f = FileAccess.open("/tmp/look183_bisect.txt", FileAccess.WRITE)
	var spec := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--look183-bisect="): spec = a.substr(17)
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 9.0): return
	for n in get_tree().root.find_children("*", "CanvasLayer", true, false): n.visible = false
	cam = Camera3D.new(); get_parent().add_child(cam); cam.fov = 65.0; cam.current = true
	for job in spec.split("@"):
		await _job(job)
	_out("done"); get_tree().quit()
func _job(job: String) -> void:
	get_tree().paused = false
	var parts := job.split(";")
	var spot := parts[0]
	var rr := parts[1].split(",")
	rect = Rect2i(int(rr[0]), int(rr[1]), int(rr[2]) - int(rr[0]), int(rr[3]) - int(rr[1]))
	dark = parts[2] == "dark"
	if not dark: col = Color.html(parts[2])
	tol = float(parts[3]) if parts.size() > 3 else 0.08
	var s: Array = []
	for r in A.R:
		if r[0] == spot: s = r
	var p: Vector3 = Spread.at(Vector3(s[1], s[2], s[3])); p.y = _floor_y(p.x, p.y, p.z)
	var t: Array = A.FACE[s[0]]
	var tp: Vector3 = Spread.at(Vector3(t[0], s[2], t[1]))
	var d := Vector3(tp.x - p.x, 0, tp.z - p.z).normalized()
	var game := get_tree().root.get_node("Game")
	game.player.global_position = p; game.player.velocity = Vector3.ZERO
	cam.global_position = p - d * 6.0 + Vector3(0, 3.0, 0); cam.look_at(p + d * 4.0 + Vector3(0, 1.0, 0))
	for i in 30:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	get_tree().paused = true; process_mode = Node.PROCESS_MODE_ALWAYS
	var base := await _count()
	get_viewport().get_texture().get_image().save_png("/tmp/look183_bisect_%s.png" % spot)
	_out("JOB %s base=%d" % [job, base])
	if base < 4: _out("  too few pixels"); return
	var pool: Array = []
	for c in get_tree().root.get_node("Main").get_children():
		if c is Node3D and c != get_parent() and not (c is Light3D): pool.append(c)
	for c in get_parent().get_children():
		if c is Node3D and c != cam and c != self and not (c is Light3D): pool.append(c)
	var depth := 0
	while depth < 14:
		var found := await _search(pool, base)
		if found == null: _out("  not found in pool of %d" % pool.size()); break
		_out("  FOUND %s (%s) children=%d %s" % [str(found.get_path()), found.get_class(), found.get_child_count(), _info(found)])
		var kids: Array = []
		for c in found.get_children():
			if c is Node3D and not (c is Light3D): kids.append(c)
		if kids.is_empty(): break
		_vis(kids, false); var k := await _count(); _vis(kids, true)
		if k > base * 0.5: _out("  the node itself draws it"); break
		pool = kids; depth += 1
func _info(n: Node) -> String:
	var s := ""
	if n.get_script(): s += " script=" + String(n.get_script().resource_path)
	if n.get_parent() and n.get_parent().get_script(): s += " parent_script=" + String(n.get_parent().get_script().resource_path)
	if n is Node3D: s += " at=" + str((n as Node3D).global_position.snapped(Vector3.ONE * 0.1))
	var mesh: Mesh = null; var mat: Material = null
	if n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh:
		mesh = (n as MultiMeshInstance3D).multimesh.mesh; mat = (n as MultiMeshInstance3D).material_override
		s += " instances=%d" % (n as MultiMeshInstance3D).multimesh.instance_count
	elif n is MeshInstance3D:
		mesh = (n as MeshInstance3D).mesh; mat = (n as MeshInstance3D).material_override
	if mesh:
		s += " mesh=" + mesh.get_class()
		if mesh is PrimitiveMesh: s += str(mesh.get("size")) if mesh.get("size") != null else ""
		if mat == null and mesh.get_surface_count() > 0: mat = mesh.surface_get_material(0)
	if mat is StandardMaterial3D:
		var sm := mat as StandardMaterial3D
		s += " std alb=%s tex=%s unsh=%s vcol=%s emi=%s" % [sm.albedo_color.to_html(false), sm.albedo_texture != null, sm.shading_mode == 0, sm.vertex_color_use_as_albedo, sm.emission_enabled]
	elif mat is ShaderMaterial and (mat as ShaderMaterial).shader: s += " shader=" + (mat as ShaderMaterial).shader.resource_path
	return s
func _search(pool: Array, base: int) -> Node:
	var lst := pool.duplicate()
	while lst.size() > 1:
		var half := lst.slice(0, lst.size() / 2)
		_vis(half, false); var k := await _count(); _vis(half, true)
		if k < base * 0.5: lst = half
		else:
			var rest := lst.slice(lst.size() / 2)
			_vis(rest, false); var k2 := await _count(); _vis(rest, true)
			if k2 < base * 0.5: lst = rest
			else: _out("  split between halves (%d / %d of %d)" % [k, k2, base]); return null
	if lst.size() == 1:
		_vis(lst, false); var k := await _count(); _vis(lst, true)
		if k < base * 0.5: return lst[0]
	return null
