extends Node
## dev: g704's materials under the game's sky, sun and grade: <n>_0 as before, <n>_1 corrected. <dir> holds pieces of the level saved
## as <place>.scn with g704's materials named "g704"; "tower" builds a far tower with its dome instead (_1 dome only, _2 dome and
## shaft: neither is corrected in the game).
##   xvfb-run godot --path . --rendering-driver vulkan --rendering-method forward_plus --resolution 800x450 res://tools/g704_bench.tscn -- <dir> <place,place..>
const TO_LIGHT := "\n	if (!OUTPUT_IS_SRGB) ALBEDO = mix(pow((ALBEDO + 0.055) / 1.055, vec3(2.4)), ALBEDO / 12.92, lessThan(ALBEDO, vec3(0.04045)));\n"
var cam := Camera3D.new()

func _ready() -> void: _run.call_deferred()

func _shot(name_: String) -> void:
	for i in 4: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(name_, 0.92)

func _run() -> void:
	var a := OS.get_cmdline_user_args(); var tag := "c" if RenderingServer.get_current_rendering_method() == "gl_compatibility" else ""
	preload("res://scripts/level/wind225/wind225.gd").ensure()
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment(); mn.env.sdfgi_enabled = false; mn.env.ssr_enabled = false; mn.env.ssil_enabled = false; mn.env.volumetric_fog_enabled = false
	get_viewport().msaa_3d = Viewport.MSAA_DISABLED; get_viewport().use_taa = false
	for c in mn.get_children(): mn.remove_child(c); add_child(c)
	cam.fov = 60; cam.far = 2000.0; add_child(cam); cam.make_current()
	for t in a[1].split(","):
		if t == "tower": await _tower(a[0], tag); continue
		var w: Node3D = (ResourceLoader.load("%s/%s.scn" % [a[0], t], "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene).instantiate(); add_child(w)
		cam.position = w.get_meta("cam"); cam.look_at(w.get_meta("at"))
		var mats := {}
		for g in w.get_children(): if (g as GeometryInstance3D).material_override and g.material_override.resource_name == "g704": mats[g.material_override] = true
		print("[g704-bench] ", t, " materials ", mats.size())
		for on in 2:
			for m: StandardMaterial3D in mats: m.vertex_color_is_srgb = on == 1
			await _shot("%s/%s_%s%d.jpg" % [a[0], t, tag, on])
		w.free()
	print("[g704-bench] all done"); get_tree().quit()

func _tower(dir: String, tag: String) -> void:
	const D := preload("res://scripts/level/dome541/dome541.gd")
	const Sky := preload("res://scripts/level/docks/skyline_look.gd")
	const K := preload("res://scripts/level/docks/sky.gd")
	var w := Node3D.new(); add_child(w)
	var cyl := CylinderMesh.new(); cyl.top_radius = 1.0; cyl.bottom_radius = 1.0; cyl.height = 1.0; cyl.radial_segments = 16; cyl.rings = 1
	var dome := SphereMesh.new(); dome.radius = 1.0; dome.height = 1.0; dome.is_hemisphere = true; D.mesh(dome)
	var tints := [Color(0.72, 0.81, 0.88), Color(0.62, 0.77, 0.85), Color(0.84, 0.89, 0.92), Color(0.9, 0.82, 0.72), Color(0.78, 0.74, 0.8)]
	var bodies := []; var domes := []
	for i in 5:
		var x := (i - 2) * 34.0 + 3.0 * i
		bodies.append([Transform3D(Basis().scaled(Vector3(12, 90, 12)), Vector3(x, 0, -200)), tints[i]])
		domes.append([Transform3D(Basis().scaled(Vector3(12, 10.8, 12)), Vector3(x, 45, -200)), Color(0.6, 0.85, 1.0) if i % 4 else Color(1.0, 0.8, 0.5)])
	var bm := Sky.material(0); var dm := D.material()
	K._mm(w, cyl, bm, bodies); K._mm(w, dome, dm, domes)
	cam.position = Vector3(0, 62, -80); cam.look_at(Vector3(0, 40, -200))
	for on in 3:
		var m: ShaderMaterial = dm if on == 1 else bm
		if on > 0:
			var sh := Shader.new(); sh.code = m.shader.code.replace("	ALBEDO = alb;", "	ALBEDO = alb;" + TO_LIGHT); m.shader = sh
		await _shot("%s/tower_%s%d.jpg" % [dir, tag, on])
	w.free()
