extends SceneTree
## g747 stills (dev only), no level: the game's sky world, fog, one big smoke column (g650) and atmos510's searchlights, before and after:
##   xvfb-run -a godot --path . --rendering-method forward_plus --fixed-fps 60 -s res://scripts/level/g747/g747_bench.gd -- --quality=pc --out=<prefix> --cam=ex,ey,ez,tx,ty,tz [--fov=70]
## Writes <prefix>_before.png and <prefix>_after.png.
class Stub extends Node3D:
	var blinkers := []; var lanes := []; var flocks := []; var horns := []; var spinners := []; var movers := []; var spins := []
const COLS := [[-44.5,0,141.5,1.3,30,.148],[43,0,140.5,1.1,24,.133],[-47.5,0,106.5,1.0,22,.309],[-69,6.4,21,.8,24,.266],[-54,-2,-66,.8,30,.332]]
var args := {}

func _initialize() -> void:
	for a in OS.get_cmdline_user_args(): if "=" in a: args[a.get_slice("=", 0).substr(2)] = a.get_slice("=", 1)
	_run.call_deferred()

func _run() -> void:
	seed(3); root.size = Vector2i(int(args.get("w", "960")), int(args.get("w", "960")) * 9 / 16)
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment(); mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = true
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	root.get_node("Game").main = mn
	var A := Stub.new(); w.add_child(A)
	load("res://scripts/level/docks/sky.gd").build(w, A)
	var sw := w.get_node("SkyWorld")
	_beams(sw)
	for c in COLS:
		var ch: Node3D = load("res://scripts/level/layout/chaos.gd").new(); w.add_child(ch); ch.set_process(false)
		ch.position = Vector3(c[0], c[1], c[2]); ch.rotation.y = -1.21; ch.column(Vector3.ZERO, c[3], c[4], c[5])
		for k in ch.get_children(): if k is GPUParticles3D: k.use_fixed_seed = true; k.seed = 7; k.preprocess = 5.0
	var f: PackedFloat64Array = args.cam.split_floats(",")
	var cam := Camera3D.new(); w.add_child(cam); cam.fov = float(args.get("fov", "70")); cam.far = 4000.0
	cam.position = Vector3(f[0], f[1], f[2]); cam.look_at(Vector3(f[3], f[4], f[5])); cam.current = true
	var G = load("res://scripts/level/g747/g747.gd")
	for k in 16: await RenderingServer.frame_post_draw
	paused = true
	for st in ["before", "after"]:
		if st == "after": for c in sw.find_children("*", "GeometryInstance3D", true, false): G.settle(c)
		for k in 3: await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s_%s.png" % [args.out, st])
	print("[g747] saved ", args.out); quit()

## five searchlights round the ring, as atmos510 stands them (its own shader and sizes)
func _beams(sw: Node) -> void:
	var A = load("res://scripts/level/atmos510/atmos510.gd")
	var cone := CylinderMesh.new(); cone.top_radius = 1.0; cone.bottom_radius = 0.03; cone.height = 1.0; cone.radial_segments = 14; cone.rings = 1; cone.cap_top = false; cone.cap_bottom = false
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = cone; mm.instance_count = 5
	for i in 5:
		var az := deg_to_rad(float(args.get("az", "110")) + i * 72.0); var el := deg_to_rad(42.0)
		var d := Vector3(cos(el) * cos(az), sin(el), cos(el) * sin(az)); var u := d.cross(Vector3.UP).normalized()
		mm.set_instance_transform(i, Transform3D(Basis(u * A.TIP_R, d * A.LEN, d.cross(u) * A.TIP_R), Vector3(cos(az) * 260.0, 5.0, sin(az) * 260.0 - 10.0) + d * (A.LEN * 0.5)))
		mm.set_instance_custom_data(i, Color(1, 0, 0, 0))
	var sh := Shader.new(); sh.code = A.CODE
	var m := ShaderMaterial.new(); m.shader = sh
	var mi := MultiMeshInstance3D.new(); mi.name = "Beams"; mi.multimesh = mm; mi.material_override = m; mi.extra_cull_margin = A.LEN; sw.add_child(mi)
