extends Node
## cam160 diag (`--cam160-diag`, with a fight run): prints the pieces (batched ones too) whose triangles cover 4+ of 13 screen rays within 2.2 m of the lens.
var _ms: Array = []
var _last := {}
var _tris := {}
var _f := 0
const S: Array[Vector2] = [Vector2(0.5, 0.5), Vector2(0.1, 0.12), Vector2(0.9, 0.12), Vector2(0.1, 0.88), Vector2(0.9, 0.88),
	Vector2(0.5, 0.1), Vector2(0.5, 0.9), Vector2(0.1, 0.5), Vector2(0.9, 0.5), Vector2(0.3, 0.3), Vector2(0.7, 0.3), Vector2(0.3, 0.7), Vector2(0.7, 0.7)]
func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--cam160-shots="): shot(); return
	if not OS.get_cmdline_user_args().has("--cam160-diag"): set_process(false); return
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 6.0): return
	for m in get_tree().root.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null or mi.skin != null: continue
		var pth := String(mi.get_path())
		if pth.contains("/Vesk/") or pth.contains("Dodger") or pth.contains("WeaponFeel") or pth.contains("WorldBeyond") or pth.contains("SkyWorld") or pth.contains("Fx"): continue
		_ms.append(mi)
	print("[cam160-diag] meshes ", _ms.size())
func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _ms.is_empty(): return
	_f += 1
	var lens := cam.global_position
	var vs := get_viewport().get_visible_rect().size
	var now := Time.get_ticks_msec()
	var dirs: Array[Vector3] = []
	for sp in S: dirs.append(cam.project_ray_normal(sp * vs))
	for mi in _ms:
		if not is_instance_valid(mi) or not (mi as MeshInstance3D).is_visible_in_tree() or (mi as MeshInstance3D).layers == 0: continue
		var m := mi as MeshInstance3D
		var bx: AABB = m.global_transform * m.get_aabb()
		if not bx.grow(2.2).has_point(lens): continue
		if not _tris.has(m.mesh): _tris[m.mesh] = m.mesh.generate_triangle_mesh()
		var tm: TriangleMesh = _tris[m.mesh]
		if tm == null: continue
		var inv := m.global_transform.affine_inverse()
		var lo := inv * lens
		var n := 0; var dsum := 0.0
		for d in dirs:
			var h := tm.intersect_ray(lo, inv.basis * (d * 2.2))
			if h.is_empty(): continue
			var wp: Vector3 = m.global_transform * (h.position as Vector3)
			var dd := wp.distance_to(lens)
			if dd <= 2.2: n += 1; dsum += dd
		if n < 3: continue
		var id := m.get_instance_id()
		if now - int(_last.get(id, -99999)) < 3000: continue
		_last[id] = now
		var col := ""
		var mt := m.get_active_material(0)
		if mt is BaseMaterial3D: col = (mt as BaseMaterial3D).albedo_color.to_html(false)
		print("[cam160-diag] f%d hits %d/13 avgd %.2f col %s lens %s %s box %s size %s cls %s" % [_f, n, dsum / n, col, lens.snapped(Vector3(.1,.1,.1)), m.get_path(), bx.position.snapped(Vector3(.1,.1,.1)), bx.size.snapped(Vector3(.1,.1,.1)), m.get_class()])

## `--cam160-shots=<prefix>` (xvfb, gl_compatibility; with --enemy-test=boss --et-bot for the arena, or --enemy-test=zone --story-from=docks for the docks):
## a free camera 2.4 m from a magnet crate (arena), or 0.45 m from a knocked red can (docks); saved as <prefix>_on.png / _off.png (`--no-cam160`)
func shot() -> void:
	while Game.level == null or Game.player == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var prefix := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--cam160-shots="): prefix = a.substr(15)
	for i in 200:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var d: Node = Game.level.get_node_or_null("Cam160")
	var cams := get_tree().get_nodes_in_group("magnet_crate")
	var lens := Vector3.INF; var tgt := Vector3.ZERO
	if not cams.is_empty():
		var c: Node3D = cams[0]
		tgt = c.global_position + Vector3(0, 0.8, 0)
		lens = tgt + Vector3(-1.9, 0.5, 1.5)
		Game.player.global_position = tgt + Vector3(3.0, 0.0, 2.0)
	else:
		for m in Game.level.get_node("React71").find_children("*", "MeshInstance3D", true, false):
			var mm := m as MeshInstance3D
			var mt := mm.get_active_material(0)
			if mt is BaseMaterial3D and (mt as BaseMaterial3D).albedo_color.to_html(false) == "b8291f":
				tgt = mm.global_transform * mm.get_aabb().get_center()
				lens = tgt + Vector3(0.45, 0.35, 0.0)
				Game.player.global_position = tgt + Vector3(2.5, -0.1, 0.0)
				break
	if lens == Vector3.INF: print("[cam160-shots] nothing to shoot"); get_tree().quit(); return
	var cam := Camera3D.new(); get_parent().get_parent().add_child(cam)
	cam.fov = 75.0; cam.current = true
	cam.global_position = lens
	cam.look_at(tgt + (Vector3(-0.5, 0, 0) if cams.is_empty() else Vector3.ZERO), Vector3.UP)
	for l in get_tree().root.find_children("*", "CanvasLayer", true, false): l.visible = false
	for i in 40:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	await RenderingServer.frame_post_draw
	var nm := "%s_%s.png" % [prefix, "on" if d != null else "off"]
	get_viewport().get_texture().get_image().save_png(nm)
	print("[cam160-shots] saved ", nm, " lens ", lens, " hidden ", (d.hid.size() if d != null else 0))
	get_tree().quit()
