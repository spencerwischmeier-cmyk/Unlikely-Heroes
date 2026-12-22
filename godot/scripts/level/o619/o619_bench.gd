## o619 bench, no level: fires and smoke of chaos.gd as the PC's own renderer draws them, old and new shader in one run.
## Saves both pictures for each camera and times the graphics side in alternating blocks. --sizes= are the fires,
## 5 m apart, --lamps= extra lamps. --cam=ex,ey,ez,tx,ty,tz[+...]
##   xvfb-run godot --path . --rendering-method forward_plus --resolution 640x360 -s res://scripts/level/o619/o619_bench.gd -- \
##     --quality=pc --out=/tmp/x --sizes=1.5 --blocks=6 --lamps=0 --cam=0,1.7,6,0,2,0
extends SceneTree
const O := preload("res://scripts/level/o619/o619.gd")
var args := {}
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--") and "=" in a: args[a.get_slice("=", 0).substr(2)] = a.get_slice("=", 1)
	_run.call_deferred()
func _box(w: Node3D, s: Vector3, p: Vector3, c: Color) -> void:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = s; mi.mesh = bm; mi.position = p; w.add_child(mi)
	var gm := StandardMaterial3D.new(); gm.albedo_color = c; mi.material_override = gm
func _run() -> void:
	seed(3)
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment(); mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	_box(w, Vector3(120, 1, 120), Vector3(0, -0.5, 0), Color(0.5, 0.42, 0.34)); _box(w, Vector3(6, 5, 0.4), Vector3(-6, 2.5, -1), Color(0.6, 0.55, 0.5))
	for i in 6: _box(w, Vector3(0.6, 3, 0.6), Vector3(-5 + i * 2, 1.5, -7), Color(0.2, 0.5, 0.6) if i % 2 else Color(0.8, 0.3, 0.2))
	for i in int(args.get("lamps", "0")):
		var l := OmniLight3D.new(); l.omni_range = 9.0; l.light_energy = 0.4; l.position = Vector3(i % 4 * 2.0 - 3.0, 2.5, i / 4 * 2.0 - 2.0); w.add_child(l)
	var ch: Node3D = load("res://scripts/level/layout/chaos.gd").new()
	var x := 0.0
	for s in String(args.get("sizes", "1.2")).split(","): ch.column(Vector3(x, 0.1, 0), float(s), 26.0); x += 5.0
	var pairs: Array = []      # [particles, new look, old look]
	var plain := {}
	for c in ch.get_children():
		ch.remove_child(c); w.add_child(c)
		if not c is GPUParticles3D: continue
		c.use_fixed_seed = true; c.seed = 7
		var m = c.draw_pass_1.material
		if not m is ShaderMaterial: continue
		if m.shader.resource_path.contains("smoke"): m.set_shader_parameter("soft_k", 0.5)      # haze577, as in the level
		if not plain.has(m):
			var old := Shader.new(); old.code = FileAccess.get_file_as_string(m.shader.resource_path)
			plain[m] = m.duplicate(); plain[m].shader = old
		pairs.append([c, m, plain[m]])
	print("[o619b] patched ", O.ON and pairs[0][1].shader.code != pairs[0][2].shader.code)
	var use := func(new: bool) -> void:
		for p in pairs: p[0].material_override = p[1] if new else p[2]
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = 75; cam.current = true
	var vp := root.get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(vp, true)
	var n := 0
	for v in String(args.cam).split("+"):
		var f: PackedFloat64Array = v.split_floats(",")
		cam.position = Vector3(f[0], f[1], f[2]); cam.look_at(Vector3(f[3], f[4], f[5]))
		use.call(true)
		for i in (30 if n == 0 else 8): await RenderingServer.frame_post_draw
		Engine.time_scale = 0.0
		for i in 3: await RenderingServer.frame_post_draw
		for k in ["new", "old", "new2", "none"]:
			if k == "none": for p in pairs: p[0].visible = false
			else: use.call(k != "old")
			for i in 3: await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s_%d_%s.png" % [args.out, n, k])
		var t := {}
		for b in int(args.get("blocks", "6")):
			for k in (["new", "old", "none"] if b % 2 == 0 else ["none", "old", "new"]):
				for p in pairs: p[0].visible = k != "none"
				if k != "none": use.call(k == "new")
				for i in 5:
					await RenderingServer.frame_post_draw
					if i > 1: t.get_or_add(k, []).append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
		var md := {}
		for k in t: t[k].sort(); md[k] = t[k][t[k].size() / 2]
		print("[o619b] cam %d ms: old %.1f new %.1f without %.1f -> smoke and fire cost %.1f -> %.1f (%.0f %%)" % [n, md.old, md.new, md.none, md.old - md.none, md.new - md.none, 100.0 * (md.new - md.none) / maxf(md.old - md.none, 0.01)])
		for p in pairs: p[0].visible = true
		Engine.time_scale = 1.0; n += 1
	quit()
