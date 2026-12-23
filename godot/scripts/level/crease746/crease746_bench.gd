extends SceneTree
## Models side by side, no level: one row per join limit in degrees (0 = as imported).
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json xvfb-run -a godot --rendering-method forward_plus --path . -s res://scripts/level/crease746/crease746_bench.gd
##     -- <out.png> <limits, e.g. 0,35,60> <normal_scale of the joined rows> <turn> <zoom> docks/truss ...
const S := preload("res://scripts/level/close499/smooth499.gd")
var a := []
var f := 0
var vps := []
var rows: PackedStringArray
const W := Vector2i(460, 400)
func _initialize() -> void:
	a = Array(OS.get_cmdline_user_args()); rows = String(a[1]).split(",")
	var we := WorldEnvironment.new(); var e := Environment.new()
	var sky := Sky.new(); var pm := ProceduralSkyMaterial.new(); pm.sky_top_color = Color(0.25, 0.45, 0.75); pm.sky_horizon_color = Color(0.8, 0.75, 0.65); pm.ground_bottom_color = Color(0.35, 0.3, 0.27); sky.sky_material = pm
	e.background_mode = Environment.BG_SKY; e.sky = sky; e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; e.ambient_light_energy = 0.45; e.tonemap_mode = Environment.TONE_MAPPER_ACES
	we.environment = e; root.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-35, 40, 0); sun.light_energy = 1.1; root.add_child(sun)
	var ms := a.slice(5)
	for i in ms.size():
		for row in rows.size():
			var m: Node3D = load("res://models/%s.glb" % ms[i]).instantiate(); root.add_child(m)
			var bb := AABB(); var any := false
			for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
				if float(rows[row]) > 0.0:
					var am := ArrayMesh.new()
					for s in mi.mesh.get_surface_count():
						var arr: Array = mi.mesh.surface_get_arrays(s)
						S.arrays(arr, float(rows[row])); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
						var mt = mi.mesh.surface_get_material(s)
						if mt is BaseMaterial3D: mt = mt.duplicate(); mt.normal_scale = float(a[2])
						am.surface_set_material(s, mt)
					mi.mesh = am
				var b := mi.global_transform * mi.mesh.get_aabb()
				bb = b if not any else bb.merge(b); any = true
			var h := Node3D.new(); root.add_child(h); m.reparent(h, false)
			var r := bb.size.length() * 0.5
			m.position -= bb.get_center(); h.scale = Vector3.ONE / r; h.rotation.y = float(a[3])
			h.position = Vector3(i * 20.0, -row * 20.0, 0)
			var vp := SubViewport.new(); vp.size = W; vp.world_3d = root.world_3d; vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA; vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			root.add_child(vp)
			var c := Camera3D.new(); vp.add_child(c); c.fov = 25.0; c.near = 0.05; c.far = 18.0
			c.look_at_from_position(h.position + Vector3(0, 0.6, 4.2 / float(a[4])), h.position); c.current = true
			vps.append(vp)
func _process(_d: float) -> bool:
	f += 1
	if f == 4:
		var nr := rows.size(); var o := Image.create(W.x * vps.size() / nr, W.y * nr, false, Image.FORMAT_RGB8)
		for i in vps.size():
			var im: Image = vps[i].get_texture().get_image(); im.convert(Image.FORMAT_RGB8); o.blit_rect(im, Rect2i(Vector2i.ZERO, W), Vector2i((i / nr) * W.x, (i % nr) * W.y))
		o.save_png(a[0]); quit()
	return false
