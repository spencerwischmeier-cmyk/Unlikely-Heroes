extends Node
## g639 stills (`--g639-shots=<dir>`, dev; xvfb + gl_compatibility + --quality=pc --draw309-pc --g639-force --no-draw498 --no-draw506, so
## that every piece has its own shadow to switch): one view of up to 6 kinds of
## piece that stand in the sun, twice in one run: <n>_off.png as before and <n>_on.png as now.
static func arg() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--g639-shots="): return a.get_slice("=", 1)
	return ""

func _ready() -> void: process_mode = Node.PROCESS_MODE_ALWAYS; _go.call_deferred()

func _go() -> void:
	var F := preload("res://scripts/level/flake265/flake265.gd")
	DirAccess.make_dir_recursive_absolute(arg())
	RenderingServer.render_loop_enabled = false            # (llvmpipe: only the stills are drawn)
	if not await F.wait(self, 14.0): return
	var S: Node = get_parent().get_node("G639")
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	var cam := Camera3D.new(); cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; add_child(cam); cam.fov = 60.0; cam.far = 600.0
	Game.player.visible = false
	var views := _views(S)
	for v in views:
		cam.global_position = v[1]; cam.look_at(v[2]); cam.make_current()
		if not await F.wait(self, 0.3): return
		for on in [false, true]:
			for e in S.changed:
				if not is_instance_valid(e[0]): continue
				var up: bool = e[1] == GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				var tw: Node = e[0].get_node_or_null("P222Shadow")
				if tw: tw.visible = on == up
				else: e[0].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on == up else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			cam.make_current()
			for k in 3: RenderingServer.force_draw(false, 0.016)
			get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [arg(), v[0], "on" if on else "off"])
		print("[g639] still ", v[0])
	get_tree().quit()

## [name, camera, looking at]: a changed piece whose top sees the sun, from beside its shadow
func _views(S: Node) -> Array:
	var out: Array = []; var kinds := {}
	var to_sun: Vector3 = (Game.main.sun as Node3D).global_basis.z.normalized()
	var side := to_sun.cross(Vector3.UP).normalized()
	var space := (get_parent() as Node3D).get_world_3d().direct_space_state
	for e in S.changed:
		if out.size() >= 6 or not is_instance_valid(e[0]) or e[1] != GeometryInstance3D.SHADOW_CASTING_SETTING_ON: continue
		var g: GeometryInstance3D = e[0]; var mm := g is MultiMeshInstance3D
		var mesh: Mesh = (g as MultiMeshInstance3D).multimesh.mesh if mm else (g as MeshInstance3D).mesh
		var kind := str(mesh.get_aabb().size.snapped(Vector3.ONE * 0.1))
		for i in ((g as MultiMeshInstance3D).multimesh.instance_count if mm else 1):
			if kinds.has(kind): break
			var w: AABB = g.global_transform * ((g as MultiMeshInstance3D).multimesh.get_instance_transform(i) if mm else Transform3D.IDENTITY) * mesh.get_aabb()
			var top := w.get_center() + Vector3.UP * (w.size.y * 0.5 + 0.05); var far := 2.0 + w.size.length() * 1.1
			var foot := Vector3(top.x, w.position.y + w.size.y * 0.3, top.z) - Vector3(to_sun.x, 0, to_sun.z) * w.size.y * 0.5
			for k: float in [1.0, -1.0]:
				var eye := foot + side * k * far + Vector3.UP * far * 0.6
				var a := space.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + to_sun * 250.0)); var b := space.intersect_ray(PhysicsRayQueryParameters3D.create(top, eye))
				if a.is_empty() and b.is_empty():
					kinds[kind] = true; out.append(["%d" % out.size(), eye, foot]); print("[g639] view %d %s" % [out.size() - 1, get_parent().get_path_to(g)]); break
	return out
