extends SceneTree
## dev: `godot --path . -s res://scripts/level/contact434/contact434_dottest.gd` under xvfb: one floor, the sun, a camera and
## the contact dot, saved to /tmp/c4t/dot.png (checks the dot draws on the compatibility renderer).
func _init() -> void:
	var root := Node3D.new(); get_root().add_child(root)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(20, 20); fl.mesh = pm
	var fm := StandardMaterial3D.new(); fm.albedo_color = Color(0.8, 0.75, 0.6); fl.material_override = fm; root.add_child(fl)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-30, 150, 0); sun.shadow_enabled = true; root.add_child(sun)
	var cam := Camera3D.new(); root.add_child(cam); cam.position = Vector3(0, 4, 6); cam.look_at(Vector3.ZERO); cam.current = true
	var C = load("res://scripts/level/contact434/contact434.gd")
	var d := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2.ONE; q.orientation = PlaneMesh.FACE_Y; d.mesh = q
	var s := Shader.new(); s.code = C.SH
	var m := ShaderMaterial.new(); m.shader = s; m.render_priority = -1; m.set_shader_parameter("a", 0.38)
	d.material_override = m; d.top_level = true; root.add_child(d)
	d.global_transform = Transform3D(Basis().scaled(Vector3(1.5, 1, 1.5)), Vector3(0, 0.03, 0))
	var J = load("res://scripts/level/jumpcue275/jumpcue275.gd")
	var d2 := MeshInstance3D.new(); d2.mesh = q
	var s2 := Shader.new(); s2.code = J.SH
	var m2 := ShaderMaterial.new(); m2.shader = s2; m2.render_priority = -1; m2.set_shader_parameter("a", 0.42)
	d2.material_override = m2; root.add_child(d2); d2.global_transform = Transform3D(Basis().scaled(Vector3(1.5, 1, 1.5)), Vector3(2.5, 0.03, 0))
	for i in 10: await process_frame
	await RenderingServer.frame_post_draw
	get_root().get_texture().get_image().save_png("/tmp/c4t/dot.png")
	quit()
