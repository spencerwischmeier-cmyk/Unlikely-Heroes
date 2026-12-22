extends Node3D
## fx495 effects bench (dev, `res://scripts/level/fx495/fx495_bench.tscn`): the real FX autoload fired in a small set with
## the level's environment and sun, on real Forward+ (lavapipe; the full level runs out of memory there). No level, no bots.
##   xvfb-run -a godot --path . --rendering-driver vulkan --rendering-method forward_plus --resolution 960x540 \
##     --fixed-fps 60 res://scripts/level/fx495/fx495_bench.tscn -- --fx495-out=/tmp/fx/on [--no-fx495] [--fx495-kinds=a,b] [--fx495-at=1,4,10,24,48,80]
## Writes <out>_<kind>_f<frame>.png. Every kind starts from the same random seed.
## `--fx495-dark` puts the set in shade; `--fx495-dist=<m>` moves the camera; `--fx495-calm` = reduced flashing.
const KINDS := "hit,sparks,wisp,trail,crate,roller,plated,boss,final,puff,dust"
var cam: Camera3D
func _arg(k: String, d := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(k + "="): return a.substr(k.length() + 1)
	return d

func _box(at: Vector3, size: Vector3, c: Color, r := 0.85, m := 0.0) -> void:
	var b := StaticBody3D.new(); var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = size; mi.mesh = bm
	var mat := StandardMaterial3D.new(); mat.albedo_color = c; mat.roughness = r; mat.metallic = m; mi.material_override = mat
	var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = size; cs.shape = sh
	b.add_child(mi); b.add_child(cs); add_child(b); b.global_position = at

func _ready() -> void:
	seed(7)
	var M = load("res://scripts/main.gd").new()      # only for its environment builder (never added to the tree)
	M._build_environment()
	for c in M.get_children(): M.remove_child(c); add_child(c)
	if OS.get_cmdline_user_args().has("--fx495-dark"):
		for c in get_children(): if c is DirectionalLight3D and (c as DirectionalLight3D).shadow_enabled: (c as Light3D).visible = false
	(M.env as Environment).sdfgi_enabled = false; (M.env as Environment).volumetric_fog_enabled = false
	M.free()
	_box(Vector3(0, -0.5, 0), Vector3(60, 1, 60), Color(0.46, 0.41, 0.35))
	for i in 9: _box(Vector3(-12 + i * 3, 0.006, -3), Vector3(0.05, 0.02, 40), Color(0.2, 0.18, 0.16))
	_box(Vector3(-5.5, 1.5, -7), Vector3(4, 3, 2), Color(0.55, 0.24, 0.15), 0.6, 0.3)
	_box(Vector3(5.5, 2.2, -8), Vector3(5, 4.4, 2), Color(0.2, 0.38, 0.42), 0.6, 0.3)
	_box(Vector3(3.2, 0.5, -1), Vector3(1, 1, 1), Color(0.6, 0.45, 0.25))
	_box(Vector3(-1.5, 0.9, 3.0), Vector3(0.5, 1.8, 0.4), Color(0.3, 0.3, 0.33))     # stands in for Vesk (scale)
	cam = Camera3D.new(); cam.fov = 70.0; add_child(cam); cam.current = true
	var d := float(_arg("--fx495-dist", "7"))
	cam.global_position = Vector3(0.9, 2.3, d); cam.look_at(Vector3(0, 1.2, 0))
	Game.reduce_flash = OS.get_cmdline_user_args().has("--fx495-calm")
	for s in ["res://scripts/systems/fx59.gd", "res://scripts/level/vfx255/vfx255.gd"]:
		var n: Node = load(s).new(); add_child(n)
	if OS.get_cmdline_user_args().has("--fx495-cost"): _cost.call_deferred()
	elif not (OS.get_cmdline_user_args().has("--fx496-cost") or OS.get_cmdline_user_args().has("--fx497-stack")): _run.call_deferred()

func _fire(kind: String) -> void:
	var paint := StandardMaterial3D.new(); paint.albedo_color = Color(0.85, 0.6, 0.15); paint.roughness = 0.5; paint.metallic = 0.3
	var P := Vector3(0, 0.8, 0)
	match kind:
		"none": pass
		"hit": FX.hit_sparks(P, Vector3(0, 0, -1), Color(1, 0.8, 0.5), 9); fx59(P)
		"sparks": FX.sparks(P, Color(0.6, 0.98, 1.0), 12, 5.0)
		"wisp": FX.wisp(P, 0.7)
		"trail": FX.smoke_trail(P, 1.0)
		"crate": FX.explosion(P, 0.6, [paint])
		"roller": _bot(P, 0.8, paint)
		"plated": _bot(P, 1.15, paint)
		"boss": FX.explosion(Vector3(0, 0.3, 0), 1.6)
		"final": _bot(P, 1.0, paint); load("res://scripts/systems/fx59.gd").big_moment(P, 1.0, false)
		"puff": FX.puff(Vector3(0, 0.2, 0), Color(0.85, 0.75, 0.6))
		"dust": FX.dust(Vector3(0, 0, 0), 12, 1.5)

func fx59(p: Vector3) -> void: load("res://scripts/systems/fx59.gd").bot_hit(p, Vector3(0, 0, -1), false)
func _bot(p: Vector3, s: float, paint: Material) -> void:
	FX.death_burst(p, s, [paint], Color(1, 0.55, 0.2))
	load("res://scripts/chars/scrap_burst.gd").burst(self, p, s, [paint], 10, [], true)

## `--fx495-cost` (headless, --fixed-fps 60): rounds of 6 bot deaths and 12 hits on one tick, fx495 on and off in turn in
## the same run: the time of the calls, and the nodes' time per frame over the 60 frames after them
func _cost() -> void:
	const X := preload("res://scripts/level/fx495/fx495.gd")
	for i in 60: await get_tree().process_frame
	var a := Mark.new(); a.process_priority = -100000; add_child(a)     # first and last to be processed: the time between is the nodes' own
	var z := Mark.new(); z.process_priority = 100000; add_child(z)
	var calls := {true: [], false: []}; var fr := {true: [], false: []}; var n := {true: "", false: ""}
	for r in 46:
		var on := r % 2 == 0
		X.ON = on
		var t0 := Time.get_ticks_usec()
		for i in 6: FX.death_burst(Vector3(i * 3 - 8, 0.8, 0), 0.8, [], Color(1, 0.55, 0.2))
		for i in 12: FX.hit_sparks(Vector3(i - 6, 1, 2), Vector3.LEFT); fx59(Vector3(i - 6, 1, 2))
		var t1 := Time.get_ticks_usec()
		if n[on] == "":
			var ems := 0; var parts := 0
			for c in FX.get_children(): if c is CPUParticles3D and c.emitting: ems += 1; parts += c.amount
			n[on] = "%d emitters, %d particles" % [ems, parts]
		var sum := 0.0
		for f in 60:
			await get_tree().process_frame
			if f > 0: sum += (z.at - a.at) / 1000.0     # (process_frame comes before the nodes: this is the frame just gone)
		if r >= 6: calls[on].append((t1 - t0) / 1000.0); fr[on].append(sum / 59.0)
		for f in 50: await get_tree().process_frame
	for on in [true, false]:
		var c: Array = calls[on]; var w: Array = fr[on]; c.sort(); w.sort()
		print("[fx495-cost] %s: %s | calls median %.2f p95 %.2f ms | frame after median %.3f p95 %.3f ms" % ["on " if on else "off", n[on], c[c.size() / 2], c[int(c.size() * 0.95)], w[w.size() / 2], w[int(w.size() * 0.95)]])
	get_tree().quit()

class Mark extends Node:
	var at := 0
	func _process(_d: float) -> void: at = Time.get_ticks_usec()

func _run() -> void:
	var out := _arg("--fx495-out", "/tmp/fx495")
	var at := Array(_arg("--fx495-at", "2,6,14,30,60").split(",")).map(func(x): return int(x))
	get_viewport().disable_3d = true
	for i in 120: await get_tree().process_frame
	for kind in _arg("--fx495-kinds", KINDS).split(","):
		seed(7)
		await get_tree().physics_frame
		_fire(kind)
		for f in range(1, int(at.max()) + 1):
			get_viewport().disable_3d = not (at.has(f) or at.has(f + 1))   # (only the frames that are saved are drawn)
			if at.has(f):
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s_%s_f%d.png" % [out, kind, f])
			else: await get_tree().process_frame
		get_viewport().disable_3d = true
		for i in 200:
			cam.current = true
			await get_tree().process_frame
		print("[fx495-bench] ", kind)
	get_tree().quit()
