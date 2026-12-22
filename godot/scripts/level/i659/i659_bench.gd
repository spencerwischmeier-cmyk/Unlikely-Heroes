extends Node
## i659 bench, no level (Forward+): bushes, a potted bush, a hedge and a flower bed under the game's own sky and sun.
##   xvfb-run godot --path . --rendering-driver vulkan --rendering-method forward_plus --resolution 960x540 res://tools/i659_bench.tscn -- <out prefix>
## Writes <prefix>_0 (nobody there), _1 (Vesk's push, a red post where he stands), and prints how far _0 is from the same view with the
## balls' plain material (must be nothing: the swapped shader has to light a leaf the same).
const I := preload("res://scripts/level/i659/i659.gd")
const G := preload("res://scripts/level/g636/g636.gd")
func _ready() -> void: _run.call_deferred()
class Bed:      # garden_kit's add_inst, one node each
	var w: Node3D
	func add_inst(_k, mesh: Mesh, m: Material, x: Transform3D, c: Color, _s) -> void:
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = mesh; mm.instance_count = 1
		mm.set_instance_transform(0, x); mm.set_instance_color(0, c)
		var i := MultiMeshInstance3D.new(); i.multimesh = mm; i.material_override = m; w.add_child(i)
func _run() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	var w := Node3D.new(); add_child(w)
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment(); mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(60, 60); fl.mesh = pm
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.5, 0.42, 0.34); fl.material_override = gm; w.add_child(fl)
	var M5 = load("res://scripts/level/mat500/mat500.gd"); var TK = load("res://scripts/level/terrace/tkit.gd")
	var mats: Array = []
	for e in [[true, "leaf", Vector3(-2.2, 0.5, 0), Vector3(1.2, 1.0, 1.2)], [true, "leaf_dark", Vector3(-3.3, 0.45, 0.3), Vector3(1.0, 0.9, 1.0)], [false, "blossom", Vector3(-1.2, 0.35, 0.5), Vector3(0.7, 0.7, 0.7)]]:
		var mi := MeshInstance3D.new(); mi.mesh = M5.puff(e[0]); mi.material_override = M5.leafy(TK.mat(e[1]), "shots_" + e[1]); mi.position = e[2]; mi.scale = e[3]; w.add_child(mi)
		mats.append(mi.material_override)
	var k := Bed.new(); k.w = w
	G.hedge(w, Transform3D(Basis(Vector3.UP, PI / 2).scaled_local(Vector3(0.8 * 0.92, 0.9, 2.4)), Vector3(3.4, 0.45, -0.4)), Color(0.35, 0.62, 0.3))
	G.cover(k, Vector3(0.6, 0.02, 0.4), 1.6, 1.4)
	for i in 14: G.stem(k, Vector3(-0.1 + 0.23 * (i % 7), 0.5 + 0.1 * (i % 3), 0.1 + 0.6 * floorf(i / 7.0)), 0.02)
	var post := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.3, 1.5, 0.3); post.mesh = bm; post.position.y = 0.75
	var rm := StandardMaterial3D.new(); rm.albedo_color = Color(0.75, 0.2, 0.15); post.material_override = rm; post.visible = false; w.add_child(post)
	var cam := Camera3D.new(); cam.fov = 50; w.add_child(cam); cam.make_current(); cam.position = Vector3(0.2, 2.0, 5.0); cam.look_at(Vector3(0.2, 0.4, 0))
	var plain := await _pic(); var again := await _pic()
	for m in mats: print("[i659-bench] taken ", I.take(m))
	var none := await _pic(); none.save_png(out + "_0.png")
	_far("plain against itself", plain, again); _far("plain against swapped", plain, none)
	post.visible = true; var n := 1
	for at in [Vector3(-2.8, 0, 0.8), Vector3(0.6, 0, 0.4), Vector3(3.2, 0, 0.35)]:
		post.position = at + Vector3(0, 0.75, 0)
		RenderingServer.global_shader_parameter_set("r495_b", Vector4(at.x, at.y, at.z, 0.32))
		(await _pic()).save_png("%s_%d.png" % [out, n]); n += 1
	get_tree().quit()
func _pic() -> Image:
	for i in 14: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()
func _far(what: String, p: Image, q: Image) -> void:
	var worst := 0.0; var sum := 0.0; var px := 0
	for y in range(200, 540, 2): for x in range(0, 960, 2):
		var a := p.get_pixel(x, y); var b := q.get_pixel(x, y); var d := maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b)))
		worst = maxf(worst, d); sum += d; px += 1
	print("[i659-bench] %s: mean %.5f, worst %.3f" % [what, sum / px, worst])
