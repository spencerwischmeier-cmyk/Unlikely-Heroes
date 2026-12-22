extends SceneTree
## eanim495 contact sheets (dev only), on a bare floor without the level, so it runs in seconds:
##   xvfb-run -a godot --path godot --rendering-method gl_compatibility --fixed-fps 60 -s res://scripts/level/eanim495/eanim495_shots.gd -- --shots=<prefix> [--only=<case>] [--no-eanim495]
## Writes <prefix>_<case>.png: 10 frames in play order, left to right, top to bottom.
class Dummy extends CharacterBody3D:
	var since_dash := 9.0
	var hull := 5
	var src := ""
	func claim_aim(_b, _t) -> bool: return true
	func enemy_shot(_a, _b) -> void: pass
	func hurt_player(_a, _b) -> void: pass
	func float_text(_a, _b, _c, _d) -> void: pass
const W := 320
const H := 260
var cam: Camera3D
var pl: Dummy
var game: Node

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/e/s"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--shots="): pre = a.get_slice("=", 1)
	game = root.get_node("Game")
	root.size = Vector2i(W, H)
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.45, 0.55, 0.65)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color.WHITE; env.environment.ambient_light_energy = 0.6
	w.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-0.9, 0.6, 0); sun.shadow_enabled = true; w.add_child(sun)
	var fl := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(80, 1, 80); cs.shape = bx; fl.add_child(cs); fl.position.y = -0.5
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = bx.size; mi.mesh = bm; fl.add_child(mi); w.add_child(fl)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.5, 0.47, 0.42); mi.material_override = gm
	pl = Dummy.new(); w.add_child(pl); pl.position = Vector3(0, 0, 14)
	cam = Camera3D.new(); w.add_child(cam); cam.fov = 40; cam.current = true
	for p in ["botmove355/botmove355", "eanim495/eanim495", "eground328/eground328"]:
		if p.begins_with("eanim") and OS.get_cmdline_user_args().has("--no-eanim495"): continue
		var n: Node = load("res://scripts/level/%s.gd" % p).new(); w.add_child(n)
	Engine.set_meta("bot_variant", 1)
	await _case(pre, "roller_roll", "enemy_roller", Vector3(0, 0.1, 0), 70, 4, false)
	await _case(pre, "roller_airkill", "enemy_roller", Vector3(0, 5, 0), 12, 3, true)
	await _case(pre, "crew_roll", "enemy_crew_roller", Vector3(0, 0.1, 0), 20, 5, false)
	await _case(pre, "crew_hammer", "enemy_crew_roller", Vector3(0, 0.1, 0), 50, 2, false)
	await _case(pre, "hornet_dive", "enemy_hornet", Vector3(0, 9, 0), 2, 6, false)
	await _case(pre, "hornet_fly", "enemy_hornet", Vector3(0, 5, 0), 90, 6, false)
	quit()

func _case(pre: String, nm: String, scr: String, at: Vector3, wait: int, step: int, kill: bool) -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--only=") and not nm.begins_with(a.get_slice("=", 1)): return
	seed(5)
	var b = load("res://scripts/%s.gd" % scr).new()
	b.combat = pl; b.player = pl
	current_scene.add_child(b); b.global_position = at
	if nm == "crew_roll": b.has_goal = true; b.goal = Vector3(4, 0, 6)
	for i in wait: await physics_frame
	if nm == "crew_hammer": b.build_t = 1.5
	var out := Image.create(W * 5, H * 2, false, Image.FORMAT_RGB8)
	for i in 10:
		if kill and i == 1: b.hp = 0.5; b.last_hit = 1.0; b.death_mode = "topple"; b.combat = null; b.damage(1.0, b.center(), Vector3(1, 0, 0))
		if nm == "crew_roll" and i == 5: b.goal = Vector3(-6, 0, 0)
		if is_instance_valid(b):
			var c: Vector3 = b.center() if not kill else Vector3(at.x, 2.2, at.z)
			cam.position = c + (Vector3(3.2, 0.7, 2.0) if not kill else Vector3(8, 1, 3)); cam.look_at(c + Vector3(0, 0.15, 0))
		await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
		out.blit_rect(im, Rect2i(0, 0, W, H), Vector2i((i % 5) * W, (i / 5) * H))
		if nm.begins_with("hornet") and is_instance_valid(b): print("%s %d body %.2f m from the collider, speed %.1f, spin %.0f deg" % [nm, i, (b.inner as Node3D).global_position.distance_to(b.global_position), b.velocity.length(), rad_to_deg(b.inner.rotation.z)])
		for k in step: await physics_frame
	out.save_png("%s_%s.png" % [pre, nm]); print("shot ", nm)
	if is_instance_valid(b): b.queue_free()
	await physics_frame
