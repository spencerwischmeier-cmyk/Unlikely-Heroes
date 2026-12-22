extends Node
## `--puff507-check=<dir>` (xvfb): 300 made-up puffs in a small world of their own, moved by traffic.gd's old formula on the
## script side and by the new shader, photographed at 24 moments and compared pixel by pixel. Quits when done.
const P507 := preload("res://scripts/level/puff507/puff507.gd")
const Traffic := preload("res://scripts/level/panic/traffic.gd")

func _mm(code: String, vp: SubViewport) -> Array:
	var q := QuadMesh.new(); q.size = Vector2(1, 1)
	var sm := ShaderMaterial.new(); var sh := Shader.new(); sh.code = code; sm.shader = sh
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = q; mm.instance_count = 300
	var i := MultiMeshInstance3D.new(); i.multimesh = mm; i.material_override = sm
	i.custom_aabb = AABB(Vector3(-3000, -2000, -3000), Vector3(6000, 4000, 6000)); i.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	RenderingServer.multimesh_set_physics_interpolated(mm.get_rid(), false)
	vp.add_child(i)
	return [mm, sm]

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_viewport().disable_3d = true
	var dir := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--puff507-check="): dir = a.get_slice("=", 1)
	DirAccess.make_dir_recursive_absolute(dir)
	if OS.get_cmdline_user_args().has("--puff507-live"): await _live(dir); return
	await get_tree().create_timer(3.0, true).timeout
	var vps: Array = []; var sides: Array = []
	for code in [Traffic.PUFF_SHADER, P507.SHADER]:
		var vp := SubViewport.new(); vp.size = Vector2i(640, 360); vp.own_world_3d = true; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		add_child(vp)
		var cam := Camera3D.new(); cam.position = Vector3(0, 10, 60); vp.add_child(cam); cam.current = true
		sides.append(_mm(code, vp)); vps.append(vp)
	var rng := RandomNumberGenerator.new(); rng.seed = 7
	var born: Array = []
	for i in 300:
		var b := {p = Vector3(rng.randf_range(-45, 45), rng.randf_range(-12, 32), rng.randf_range(-30, 25)), v = Vector3(rng.randf_range(-2, 2), rng.randf_range(0, 3), rng.randf_range(-2, 2)),
			c = Color(rng.randf(), rng.randf(), rng.randf(), rng.randf_range(0.3, 1.0)), s = rng.randf_range(0.5, 5.0), l = rng.randf_range(0.5, 9.0), t = 1800.0 + rng.randf_range(0.0, 6.0)}
		born.append(b)
		sides[1][0].set_instance_transform(i, P507.row(b.p, b.v, b.s, b.l, b.t)); sides[1][0].set_instance_color(i, b.c)
	var worst := 0; var over := 0; var lit := 0
	for k in 24:
		var now := 1800.0 + 6.1 + k * 0.4
		for i in 300:
			var b: Dictionary = born[i]
			var u: float = (now - b.t) / b.l
			var sc: float = b.s * (0.6 + u * 1.8) if u < 1.0 else 0.001
			sides[0][0].set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * sc), b.p + b.v * (now - b.t) if u < 1.0 else Vector3(0, -3000, 0)))
			sides[0][0].set_instance_color(i, Color(b.c.r, b.c.g, b.c.b, b.c.a * (1.0 - u) * minf(1.0, u * 8.0 + 0.2) if u < 1.0 else 0.0))
		sides[1][1].set_shader_parameter("now", now)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var a: Image = vps[0].get_texture().get_image(); var c: Image = vps[1].get_texture().get_image()
		a.convert(Image.FORMAT_RGB8); c.convert(Image.FORMAT_RGB8)
		if k == 3: a.save_png(dir + "/old.png"); c.save_png(dir + "/new.png")
		var da := a.get_data(); var dc := c.get_data()
		var bg := a.get_pixel(0, 0)
		for i in range(0, da.size(), 3):
			var d := maxi(absi(da[i] - dc[i]), maxi(absi(da[i + 1] - dc[i + 1]), absi(da[i + 2] - dc[i + 2])))
			worst = maxi(worst, d)
			if d > 3: over += 1
			if absi(da[i] - bg.r8) + absi(da[i + 1] - bg.g8) + absi(da[i + 2] - bg.b8) > 12: lit += 1
	print("[puff507-check] 24 moments: %d smoke pixels, %d differ by more than 3 of 255, largest difference %d" % [lit, over, worst])
	get_tree().quit()

## `--puff507-live`: the level's own trails instead: a picture from 90 m off the newest puff, 25 s in
func _live(dir: String) -> void:
	await get_tree().create_timer(25.0, true).timeout
	var tr: Node3D = Game.level.find_child("Traffic", true, false)
	var i: int = posmod(tr.puff_next - 1, tr.MAX_PUFFS)
	var at: Vector3 = tr.pf_pos[i]
	var vp := SubViewport.new(); vp.size = Vector2i(960, 540); vp.world_3d = get_viewport().world_3d; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var cam := Camera3D.new(); cam.far = 600.0; cam.cull_mask = 1; vp.add_child(cam); cam.current = true
	cam.look_at_from_position(at + Vector3(60, 25, 60), at)
	for k in 3: await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png("%s/live_%s.png" % [dir, "new" if P507.ON else "old"])
	print("[puff507-check] live: traffic at %s, puff no. %d" % [tr.global_transform, tr.puff_next])
	get_tree().quit()
