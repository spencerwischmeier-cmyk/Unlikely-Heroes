extends Node
## screen508 dev tool (`--screen508-views`, works with `--no-screen508` too): from 16 spots on every deck and 8 directions,
## in how many views is a piece that reads the screen picture inside the view and its draw distance (walls not counted:
## the renderer does not skip pieces behind them either)?
var t := 0.0
func _process(dt: float) -> void:
	t += dt
	if t < 25.0: return
	set_process(false)
	var users := []
	for g: GeometryInstance3D in Game.main.find_children("*", "GeometryInstance3D", true, false):
		var ms: Array = [g.material_override, g.material_overlay]
		if g is MeshInstance3D and g.mesh:
			for i in g.mesh.get_surface_count(): ms.append(g.get_active_material(i))
		for m in ms:
			if m is ShaderMaterial and m.shader and m.shader.code.contains("hint_screen_texture") and g.is_visible_in_tree():
				var a: AABB = g.global_transform * g.get_aabb(); users.append([a.get_center(), a.size.length() * 0.5, g.visibility_range_begin, g.visibility_range_end]); break
	var ty := tan(deg_to_rad(get_viewport().get_camera_3d().fov * 0.5)); var tx := ty * 16.0 / 9.0
	var tot := 0; var hit := 0
	for n in Game.level.islands:
		var r: Rect2 = Game.level.islands[n]
		for i in 16: for k in 8:
			var p := Vector3(r.position.x + r.size.x * (i % 4 + 0.5) / 4.0, float(Game.level.heights[n]) + 3.0, r.position.y + r.size.y * (i / 4 + 0.5) / 4.0)
			var inv := Transform3D(Basis(Vector3.UP, k * TAU / 8.0) * Basis(Vector3.RIGHT, -0.12), p).affine_inverse()
			tot += 1
			for u in users:
				var d := p.distance_to(u[0])
				if d < u[2] or (u[3] > 0.0 and d > u[3]): continue
				var q: Vector3 = inv * (u[0] as Vector3); var rr: float = u[1]
				if -q.z > -rr and absf(q.x) < -q.z * tx + rr * 1.3 and absf(q.y) < -q.z * ty + rr * 1.3: hit += 1; break
	print("[screen508] %d pieces read the picture; %d of %d views have one (%.0f%%)" % [users.size(), hit, tot, 100.0 * hit / tot])
	get_tree().quit()
