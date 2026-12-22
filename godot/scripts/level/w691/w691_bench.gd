extends Node
## w691 bench, no level: the far world alone (docks/sky.gd, env402's houses, w691) under the game's sky and sun.
##   xvfb-run godot --path . --rendering-driver vulkan --rendering-method forward_plus --resolution 960x540 res://tools/w691_bench.tscn -- --out=<prefix>
## Close views off / on, then four frames of one view 1.5 s apart. Without --out (works headless) = only the census.
class Stub extends Node3D:
	var blinkers := []; var lanes := []; var flocks := []; var horns := []; var spinners := []
const W := preload("res://scripts/level/w691/w691.gd")
const VIEWS := {      # [from, at, fov]
	"smoke": [Vector3(-34, 24, -186), Vector3(-60, 16, -230), 55.0],
	"pier": [Vector3(150, 22, 6), Vector3(205, 4, 10), 55.0],
	"west": [Vector3(-44, 2, 40), Vector3(-190, 8, 60), 30.0],
	"tops": [Vector3(-44, 46, -170), Vector3(-60, 58, -230), 50.0],
	"near": [Vector3(-52, 24, -198), Vector3(-60, 17, -225), 40.0],
}
func _ready() -> void: _run.call_deferred()

func _run() -> void:
	var out := ""; var only := ""; var a := OS.get_cmdline_user_args()
	for s in a:
		if s.begins_with("--out="): out = s.get_slice("=", 1)
		elif s.begins_with("--only="): only = s.get_slice("=", 1)
	var root := Node3D.new(); add_child(root)
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment(); mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); root.add_child(c)
	load("res://scripts/level/wind225/wind225.gd").ensure()
	RenderingServer.global_shader_parameter_add(&"w651", RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(0, 0, 1e4, 0))      # no cloud shadows here
	var A := Stub.new(); root.add_child(A)
	load("res://scripts/level/docks/sky.gd").build(root, A)
	var B = load("res://scripts/level/env361/env361_kit.gd").CBatch.new()
	var host := Node3D.new(); host.name = "Env402_sky"; root.add_child(host)
	load("res://scripts/level/env402/areas/e402_sky.gd").build(root, B, host); B.flush(host, false, 0.0)
	var w: Node = W.new(); w.L = root; w.log_on = true; root.add_child(w)
	for i in 40: await get_tree().process_frame
	if out == "": get_tree().quit(); return
	var cam := Camera3D.new(); cam.far = 4000.0; root.add_child(cam); cam.make_current()
	for v in VIEWS:
		if only != "" and not only.split(",").has(v): continue
		cam.position = VIEWS[v][0]; cam.look_at(VIEWS[v][1]); cam.fov = VIEWS[v][2]
		for on in 2:
			w.set_shown(on == 1); await _still("%s_%s_%d.png" % [out, v, on], 8)
	cam.position = VIEWS.pier[0]; cam.look_at(Vector3(205, 0, 14)); cam.fov = 22.0
	for i in 4:
		if only != "" and not only.contains("strip"): break
		await get_tree().create_timer(1.5).timeout
		await _still("%s_strip_%d.png" % [out, i], 1)
	print("[w691-bench] done"); get_tree().quit()

func _still(p: String, frames: int) -> void:
	for i in frames: await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(p)
