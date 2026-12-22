extends SceneTree
## `xvfb-run godot --path . --rendering-method gl_compatibility -s res://scripts/level/zone585/zone585_check.gd -- --quality=pc`: one group whole and
## one in patches, a camera walking out of range and back: the pictures must be the same at every step (the engine's margin included).
func grp(layer: int) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; var b := BoxMesh.new(); b.size = Vector3(3, 6, 3); mm.mesh = b; mm.instance_count = 100
	for i in 100: mm.set_instance_transform(i, Transform3D(Basis(), Vector3((i % 10) * 10 - 45, 0, (i / 10) * 10 - 45)))
	var g := MultiMeshInstance3D.new(); g.multimesh = mm; g.layers = layer; g.visibility_range_end = 120.0; g.visibility_range_end_margin = 8.0; g.position = Vector3(20, 0, 0)
	return g
func _init() -> void:
	var a := grp(1); root.add_child(a); var g := grp(2); root.add_child(g)
	await process_frame
	var Z = load("res://scripts/level/zone585/zone585.gd").new()
	print("[zone585] in range rule: ", Z._range_ok(g))
	var made: Array[MultiMeshInstance3D] = []
	for q in 4:
		var m2 := MultiMesh.new(); m2.transform_format = MultiMesh.TRANSFORM_3D; m2.mesh = g.multimesh.mesh; m2.instance_count = 25
		var k := 0
		for i in 100: if int(i % 10 >= 5) + 2 * int(i / 10 >= 5) == q: m2.set_instance_transform(k, g.multimesh.get_instance_transform(i)); k += 1
		var n := MultiMeshInstance3D.new(); n.multimesh = m2; n.layers = 2; made.append(n)
	for n in made: g.add_child(n)
	Z._added(g, made); g.multimesh.visible_instance_count = 0; g.multimesh = g.multimesh
	var cams := []; var vps := []
	for l in [1, 2]:
		var v := SubViewport.new(); v.size = Vector2i(160, 90); v.render_target_update_mode = SubViewport.UPDATE_ALWAYS; v.world_3d = root.world_3d; root.add_child(v)
		var c := Camera3D.new(); c.far = 500; c.cull_mask = l; v.add_child(c); c.make_current(); cams.append(c); vps.append(v)
	var bad := 0; var shown := 0; var n := 0; var flips := []; var was := false
	for d in range(100, 142, 1) + range(140, 98, -1) + [30, 0, -40, -110, -125, -140, -110, 0]:
		for c in cams: c.position = Vector3(20 + d, 4, 3); c.rotation.y = PI / 2 if d >= 0 else -PI / 2
		for k in 3: await RenderingServer.frame_post_draw
		var x: Image = vps[0].get_texture().get_image(); var y: Image = vps[1].get_texture().get_image()
		n += 1; var same: bool = x.get_data() == y.get_data(); if not same: bad += 1; print("[zone585] differ at ", d)
		var bg := x.get_pixel(1, 1); var any := false
		for px in range(0, 160, 2): any = any or absf(x.get_pixel(px, 46).r - bg.r) > 0.02 or absf(x.get_pixel(px, 44).r - bg.r) > 0.02
		shown += int(any); if any != was: flips.append(d); was = any
	print("[zone585] %d places, %d differ, group visible in %d, changes at %s" % [n, bad, shown, flips]); print("[zone585] %s" % ("ALL PASS" if bad == 0 and shown > 0 and shown < n else "FAILED")); quit(bad)
