extends SceneTree
## o741 bench (dev): from how far can the smallest particles still be seen? The game's own emitters and environment on Forward+ with TAA.
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --path . -s res://scripts/level/o741/o741_bench.gd --rendering-method forward_plus
##     --resolution 640x360 --fixed-fps 30 -- --o741-kind=ash|garden|arena|fire [--o741-dist=5,10,20] [--o741-out=/tmp/x] [--o741-no-taa]
## 640x360 through a 20.9 degree lens has the same pixels to a metre as 1920x1080 at the game's 58. Distances are from the lens to the
## nearest side of the emitter's own culling box. Each spot is drawn with the particles, without, and without again (the noise floor), 6 frames each.
var w: Node3D
var cam: Camera3D

func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with(k + "="): return a.get_slice("=", 1)
	return d

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	seed(3); var kind := _arg("--o741-kind", "garden")
	w = Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment(); mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	var holder := Node3D.new(); w.add_child(holder)
	match kind:
		"ash", "garden": load("res://scripts/level/gardens/gardens_look.gd")._air(holder)
		"arena": load("res://scripts/level/yard/arena_look.gd")._ember_field(holder, Vector3.ZERO, Vector3(52, 12, 56))
		"fire":
			var ch: Node3D = load("res://scripts/level/layout/chaos.gd").new(); holder.add_child(ch); ch.embers(Vector3.ZERO, 1.0)
	var p: GPUParticles3D = null
	for n in holder.find_children("*", "GPUParticles3D", true, false):
		if p == null and (kind != "ash" or n.amount == 220): p = n
		else: n.visible = false
	p.use_fixed_seed = true; p.seed = 7
	var box := p.global_transform * p.visibility_aabb; var mid := box.get_center()
	for q in [[0.10, 0.0], [0.45, 0.5]]:          # a dark wall and a lighter one behind the particles, side by side
		var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(400, 400, 1); mi.mesh = bm; w.add_child(mi)
		mi.position = Vector3(mid.x + (200.0 if q[1] > 0.0 else -200.0), mid.y, box.position.z - 2.0)
		var gm := StandardMaterial3D.new(); gm.albedo_color = Color(q[0], q[0] * 0.9, q[0] * 0.8); gm.roughness = 1.0; mi.material_override = gm
	cam = Camera3D.new(); w.add_child(cam); cam.fov = 20.9; cam.far = 900.0; cam.current = true
	root.use_taa = not OS.get_cmdline_user_args().has("--o741-no-taa"); root.msaa_3d = Viewport.MSAA_DISABLED
	print("[o741b] %s: %d particles, box %s, %s" % [kind, p.amount, box, RenderingServer.get_current_rendering_method()])
	if OS.get_cmdline_user_args().has("--o741-live"): await _live(holder, p, box); quit(); return
	for ds in _arg("--o741-dist", "4,8,12,16,20,25,30,40,60").split(","):
		cam.position = Vector3(mid.x, mid.y, box.end.z + float(ds)); cam.rotation = Vector3.ZERO
		p.visible = true
		for i in 20: await RenderingServer.frame_post_draw
		var on := await _shots(); p.visible = false
		for i in 16: await RenderingServer.frame_post_draw
		var off := await _shots(); var off2 := await _shots()
		var r := _diff(on, off); var z := _diff(off, off2)
		print("[o741b] %s %3s m: biggest %3d of 255, pixels over 3: %5d, over 8: %5d | noise: biggest %d, over 3: %d" % [kind, ds, r[0], r[1], r[2], z[0], z[1]])
		if _arg("--o741-out", "") != "": on[0].save_png("%s_%s_%s_on.png" % [_arg("--o741-out", ""), kind, ds]); off[0].save_png("%s_%s_%s_off.png" % [_arg("--o741-out", ""), kind, ds])
	quit()

## --o741-live: the real o741 node steers the emitter while the lens backs off and returns
func _live(holder: Node3D, p: GPUParticles3D, box: AABB) -> void:
	for n in p.get_parent().get_children(): if n != p: n.free()
	p.get_parent().reparent(w)
	var o: Node = load("res://scripts/level/o741/o741.gd").new(); o._t = 6.0; w.add_child(o)
	for i in 10: await RenderingServer.frame_post_draw
	for d in [12.0, 27.0, 40.0, 12.0]:
		cam.position = Vector3(box.get_center().x, box.get_center().y, o.list[0].box.end.z + d)
		for i in 20: await RenderingServer.frame_post_draw
		var a := await _shots(); var was := p.visible; p.visible = false
		for i in 16: await RenderingServer.frame_post_draw
		var r := _diff(a, await _shots()); p.visible = was
		print("[o741b] live %.0f m: layers %d thin %.2f rest %s | biggest %d, over 8: %d" % [d, p.layers, p.transparency, o.list[0].rest, r[0], r[2]])

func _shots() -> Array:
	var a := []
	for i in 6:
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8); a.append(im)
	return a

## worst frame of the six
func _diff(a: Array, b: Array) -> Array:
	var out := [0, 0, 0]
	for i in a.size():
		if a[i].get_data() == b[i].get_data(): continue
		var x: PackedByteArray = a[i].get_data(); var y: PackedByteArray = b[i].get_data(); var mx := 0; var n3 := 0; var n8 := 0
		for k in range(0, x.size(), 3):
			var d := maxi(absi(x[k] - y[k]), maxi(absi(x[k + 1] - y[k + 1]), absi(x[k + 2] - y[k + 2])))
			if d > mx: mx = d
			if d > 3: n3 += 1
			if d > 8: n8 += 1
		out = [maxi(out[0], mx), maxi(out[1], n3), maxi(out[2], n8)]
	return out
