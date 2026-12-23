extends Node
## g745 bench, no level: the arena's and the Row's marks at their real sizes on a plain floor, old and new from the same spots.
##   xvfb-run godot --path . --rendering-method forward_plus --resolution 1280x720 res://tools/g745_bench.tscn -- <out prefix>
const Kit := preload("res://scripts/level/yard/look52_kit.gd")
const Tex := preload("res://scripts/level/arenafloor/arenafloor_tex.gd")
const X := preload("res://scripts/level/g745/g745.gd")
const YEL := Color(0.96, 0.78, 0.28)
var w: Node3D

func _ready() -> void: _run.call_deferred()

func _q(key: String, tex: Texture2D, col: Color, xf: Transform3D, add := false) -> void:
	var m := MeshInstance3D.new(); m.mesh = Kit.uquad(); m.material_override = Kit.decal_mat(key, tex, col, add); m.transform = xf
	w.add_child(m)

func _marks(on: bool) -> void:
	X.ON = on; Kit._cache.clear(); Tex._tex.clear()
	for c in w.get_children(): c.free()
	var star := X.tex("afc_star")
	_q("star", star if star else Tex.crack(0, true), Color.WHITE, Kit.floor_tf(Vector3(0, 0.021, 0), 11.0, 11.0, 0.4))
	_q("dring", Kit.ring_tex(34, 0.04), Color(YEL, 0.55), Kit.floor_tf(Vector3(0, 0.032, 0), 22.4, 22.4))
	_q("rring", Kit.ring_tex(1, 0.035, false), Color(0.9, 0.3, 0.18, 0.45), Kit.floor_tf(Vector3(0, 0.032, 0), 14.0, 14.0))
	_q("ring_a", Kit.ring_tex(22, 0.05), Color(YEL, 0.5), Kit.floor_tf(Vector3(30, 0.032, 0), 16.4, 16.4))
	_q("cring", Kit.ring_tex(16, 0.16), Color(YEL, 0.4), Kit.floor_tf(Vector3(0, 0.032, 14), 5.0, 5.0))
	for v in 3:
		var p := Vector3(-9.0 + v * 6.0, 0, 21)
		_q("soot", Kit.soot_tex(), Color.WHITE, Kit.floor_tf(p + Vector3(0, 0.03, 0), 5.95, 4.55))
		_q("crack%d" % v, Kit.crack_tex(v), Color(1.4, 0.8, 0.5, 0.9), Kit.floor_tf(p + Vector3(0, 0.038, 0), 4.35, 4.35), true)
		_q("streak%d" % v, Kit.streak_tex(v), Color.WHITE, Kit.face_tf(Vector3(-20.0 + v * 1.6, 1.6, 20.01), Vector3(0, 0, 1), 1.2, 1.3))

func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var env := Environment.new(); env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.5, 0.42, 0.4)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.6, 0.6, 0.7); env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-32, 40, 0); sun.light_color = Color(1, 0.86, 0.7); add_child(sun)
	for b in [[Vector3(120, 0.2, 120), Vector3(0, -0.1, 0), Color(0.45, 0.4, 0.35)], [Vector3(6, 3, 1), Vector3(-19, 1.5, 19.5), Color(0.3, 0.42, 0.46)]]:
		var bm := BoxMesh.new(); bm.size = b[0]
		var mat := StandardMaterial3D.new(); mat.albedo_color = b[2]; mat.roughness = 0.9
		var mi := MeshInstance3D.new(); mi.mesh = bm; mi.position = b[1]; mi.material_override = mat; add_child(mi)
	w = Node3D.new(); add_child(w)
	var cam := Camera3D.new(); cam.fov = 70; add_child(cam); cam.make_current()
	for on in [false, true]:
		_marks(on)
		for v in [["star", Vector3(2, 2.4, 7.5), Vector3(0, 0, 1.5)], ["danger", Vector3(-1, 2.2, 14.5), Vector3(0, 0, 9.5)], ["row", Vector3(30, 2.2, 11.5), Vector3(30, 0, 6.5)],
				["cracks", Vector3(-6, 2.4, 25.5), Vector3(-6, 0, 21)], ["entry", Vector3(0, 2.2, 18.0), Vector3(0, 0, 14.5)], ["rust", Vector3(-18.4, 1.6, 22.2), Vector3(-18.4, 1.5, 20)]]:
			cam.position = v[1]; cam.look_at(v[2])
			for i in 3: await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s_%s_%s.png" % [out, v[0], "new" if on else "old"])
	get_tree().quit()
