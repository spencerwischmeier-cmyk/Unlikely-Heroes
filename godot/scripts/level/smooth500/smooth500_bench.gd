extends SceneTree
## Compare a model's shading as imported (top) and with its normals joined (bottom), framed by size, no level.
##   ... -s res://scripts/level/smooth500/smooth500_bench.gd -- <out.png> <join limit deg> <normal_scale> <turn> <zoom> model.glb ...   (320x200 window, xvfb)
const S := preload("res://scripts/level/close499/smooth499.gd")
var a := []
var f := 0
var vps := []
var W := Vector2i(500, 500)
func _initialize() -> void:
	a = Array(OS.get_cmdline_user_args())
	var we := WorldEnvironment.new(); var e := Environment.new()
	var sky := Sky.new(); var pm := ProceduralSkyMaterial.new(); pm.sky_top_color = Color(0.25, 0.45, 0.75); pm.sky_horizon_color = Color(0.8, 0.75, 0.65); pm.ground_bottom_color = Color(0.35, 0.3, 0.27); sky.sky_material = pm
	e.background_mode = Environment.BG_SKY; e.sky = sky; e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; e.ambient_light_energy = 0.45; e.tonemap_mode = Environment.TONE_MAPPER_ACES
	we.environment = e; root.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-35, 40, 0); sun.light_energy = 1.1; root.add_child(sun)
	var ms := a.slice(5)
	for i in ms.size():
		for row in 2:
			var m: Node3D = load(ms[i]).instantiate(); root.add_child(m)
			var bb := AABB(); var any := false
			for mi: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
				if row == 1 and mi.mesh is ArrayMesh:
					var am := ArrayMesh.new()
					for s in mi.mesh.get_surface_count():
						var arr: Array = mi.mesh.surface_get_arrays(s)
						if arr[Mesh.ARRAY_NORMAL] != null and arr[Mesh.ARRAY_INDEX] != null: S.arrays(arr, float(a[1]))
						am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
						var mt = mi.mesh.surface_get_material(s)
						if mt is BaseMaterial3D: mt = mt.duplicate(); mt.normal_scale = float(a[2])
						am.surface_set_material(s, mt)
					mi.mesh = am
				var b := mi.global_transform * mi.mesh.get_aabb()
				bb = b if not any else bb.merge(b); any = true
			var h := Node3D.new(); root.add_child(h); m.reparent(h, false)
			var r := bb.size.length() * 0.5
			m.position = (m.position - bb.get_center()); h.scale = Vector3.ONE / r; h.rotation.y = float(a[3])
			h.position = Vector3(i * 20.0, -row * 20.0, 0)
			var vp := SubViewport.new(); vp.size = W; vp.msaa_3d = Viewport.MSAA_2X; vp.world_3d = root.world_3d; vp.render_target_update_mode = SubViewport.UPDATE_ONCE
			root.add_child(vp)
			var c := Camera3D.new(); vp.add_child(c); c.fov = 25.0; c.near = 0.05; c.far = 18.0
			c.look_at_from_position(h.position + Vector3(0, 0.6, 4.2 / float(a[4])), h.position); c.current = true
			vps.append(vp)
func _process(_d: float) -> bool:
	f += 1
	if f == 3:
		var n := vps.size() / 2
		var o := Image.create(W.x * n, W.y * 2, false, Image.FORMAT_RGB8)
		for i in vps.size():
			var im: Image = vps[i].get_texture().get_image(); im.convert(Image.FORMAT_RGB8); o.blit_rect(im, Rect2i(Vector2i.ZERO, W), Vector2i((i / 2) * W.x, (i % 2) * W.y))
		o.save_png(a[0]); quit()
	return false
