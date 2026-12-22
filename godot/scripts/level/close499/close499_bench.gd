extends SceneTree
## close499 bench (no level): models up close under the game's sun and environment, as the PC drew them (m54, top) and as it draws them now (bottom).
##   xvfb-run -a -s "-screen 0 640x480x24" godot --path . --rendering-method gl_compatibility --resolution 320x200 \
##     -s res://scripts/level/close499/close499_bench.gd -- <out.png> <size m> <look-at height> <turn> - model.glb[,look.webp] ...
const C499 := preload("res://scripts/level/close499/close499.gd")
var a := []
var f := 0
var vps := []
const W := Vector2i(1800, 550)
func _initialize() -> void:
	a = Array(OS.get_cmdline_user_args())
	var we := WorldEnvironment.new(); var e := Environment.new()
	var sky := Sky.new(); var pm := ProceduralSkyMaterial.new(); pm.sky_top_color = Color(0.25, 0.45, 0.75); pm.sky_horizon_color = Color(0.8, 0.75, 0.65); pm.ground_bottom_color = Color(0.35, 0.3, 0.27); sky.sky_material = pm
	e.background_mode = Environment.BG_SKY; e.sky = sky
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; e.ambient_light_energy = 0.45
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	we.environment = e; root.add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-35, 40, 0); sun.light_energy = 1.1; sun.shadow_enabled = true; root.add_child(sun)
	root.msaa_3d = Viewport.MSAA_4X
	var ms := a.slice(5)
	var size := float(a[1])
	var step := size * 3.0 / ms.size() if ms.size() > 1 else 0.0
	var fresh := {}
	for row in 2:
		for i in ms.size():
			var p: PackedStringArray = String(ms[i]).split(",")
			if row == 0: p[0] = "res://models/m54/" + p[0].get_file()
			var m: Node3D = load(p[0]).instantiate()
			for mi in m.find_children("*", "MeshInstance3D", true, false):
				if row == 1:
					if not fresh.has(mi.mesh):
						var d: ArrayMesh = mi.mesh.duplicate(); d.surface_set_material(0, d.surface_get_material(0).duplicate())
						if mi.skin != null: C499._swap(d, load(C499.DIR % p[0].get_file().get_basename()))
						fresh[mi.mesh] = d
					mi.mesh = fresh[mi.mesh]
				if p.size() > 1:
					var mt: StandardMaterial3D = mi.mesh.surface_get_material(0).duplicate(); mt.albedo_texture = load(p[1]); mi.set_surface_override_material(0, mt)
			root.add_child(m)
			m.position = Vector3((i - (ms.size() - 1) * 0.5) * step, -float(a[2]) - row * 60.0, 0)
			m.rotation.y = float(a[3])
			var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
			if ap and ap.has_animation("idle"): ap.play("idle"); ap.seek(0.5, true)
	for row in 2:
		var vp := SubViewport.new(); vp.size = W; vp.msaa_3d = Viewport.MSAA_4X; vp.world_3d = root.world_3d; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		var c := Camera3D.new(); vp.add_child(c); c.fov = 30.0; c.near = 0.05
		c.look_at_from_position(Vector3(0, -row * 60.0 + size * 0.1, size / (2.0 * tan(deg_to_rad(15.0)))), Vector3(0, -row * 60.0, 0)); c.current = true
		vps.append(vp)
func _process(_d: float) -> bool:
	f += 1
	if f == 8:
		var o := Image.create(W.x, W.y * 2, false, Image.FORMAT_RGB8)
		for r in 2:
			var im: Image = vps[r].get_texture().get_image(); im.convert(Image.FORMAT_RGB8); o.blit_rect(im, Rect2i(Vector2i.ZERO, W), Vector2i(0, r * W.y))
		o.save_png(a[0]); quit()
	return false
