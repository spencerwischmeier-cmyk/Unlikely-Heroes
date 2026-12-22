extends SceneTree
## flash503 contact sheets (dev only), on a bare floor under the game's own sky, sun and grade, so no level is built:
##   xvfb-run -a godot --path godot [--rendering-method gl_compatibility] --fixed-fps 60 -s res://scripts/level/flash503/flash503_shots.gd -- --shots=<prefix> [--no-flash503]
## Writes <prefix>.png: one row each for the roller, plated roller, hornet, crew roller, Crane Bot, barricade and Vesk;
## columns are untouched, then 1, 3 and 6 ticks after a hit, then a second after.
class Dummy extends CharacterBody3D:
	var since_dash := 9.0
	var hull := 5
	var src := ""
	func claim_aim(_b, _t) -> bool: return true
	func enemy_shot(_a, _b) -> void: pass
	func hurt_player(_a, _b) -> void: pass
	func float_text(_a, _b, _c, _d) -> void: pass
const W := 420
const H := 340
const AT := [0, 1, 3, 6, 60]
var cam: Camera3D
var pl: Dummy
var rows: Array[Image] = []

func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var pre := "/tmp/f503"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--shots="): pre = a.get_slice("=", 1)
	root.size = Vector2i(W, H)
	var w := Node3D.new(); root.add_child(w); current_scene = w
	var mn: Node = load("res://scripts/main.gd").new()
	mn._build_environment()
	mn.env.sdfgi_enabled = false; mn.env.volumetric_fog_enabled = false
	for c in mn.get_children(): mn.remove_child(c); w.add_child(c)
	var fl := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(80, 1, 80); cs.shape = bx; fl.add_child(cs); fl.position.y = -0.5
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = bx.size; mi.mesh = bm; fl.add_child(mi); w.add_child(fl)
	var gm := StandardMaterial3D.new(); gm.albedo_color = Color(0.5, 0.42, 0.34); mi.material_override = gm
	pl = Dummy.new(); w.add_child(pl); pl.position = Vector3(0, 0, 14)
	cam = Camera3D.new(); w.add_child(cam); cam.fov = 40; cam.current = true
	Engine.set_meta("bot_variant", 1)
	for s in ["enemy_roller", "plated", "enemy_hornet", "enemy_crew_roller", "cranebot", "crew_barricade", "vesk"]:
		var only := ""
		for a in OS.get_cmdline_user_args(): if a.begins_with("--only="): only = a.get_slice("=", 1)
		if only == "" or s in only.split(","): await _row(s)
	var out := Image.create(W * AT.size(), H * rows.size(), false, Image.FORMAT_RGB8)
	for i in rows.size(): out.blit_rect(rows[i], Rect2i(0, 0, W * AT.size(), H), Vector2i(0, i * H))
	out.save_png(pre + ".png"); print("[flash503] saved ", pre, ".png")
	quit()

func _row(s: String) -> void:
	seed(5)
	var b: Node3D
	var mats: Array = []
	var pg: Node
	if s == "vesk":
		pg = load("res://scripts/player.gd").new()
		b = load(load("res://scripts/hero_pick.gd").model()).instantiate()
		b.scale = Vector3.ONE * 1.0; current_scene.add_child(b)
		pg._hurt_flash(b); mats = pg.fur_mats
	else:
		b = load("res://scripts/%s.gd" % ("enemy_roller" if s == "plated" else s)).new()
		if s == "plated": b.plated = true
		if "combat" in b: b.combat = pl
		if "player" in b: b.player = pl
		current_scene.add_child(b); b.global_position = Vector3(0, 3 if s == "enemy_hornet" else 0, 0)
	RenderingServer.render_loop_enabled = false
	for i in 50: await physics_frame
	RenderingServer.render_loop_enabled = true
	b.process_mode = Node.PROCESS_MODE_DISABLED     # hold it still; only the flash runs
	if s == "cranebot": b.visible = true; b.global_position = Vector3.ZERO; b.reset_physics_interpolation()
	if s == "crew_barricade": b.model.position.y = 0.0; b.model.reset_physics_interpolation()
	var c: Vector3 = b.center() if b.has_method("center") else b.global_position + Vector3(0, 0.9, 0)
	var d := 11.0 if s == "cranebot" else 3.4
	cam.position = c + Vector3(0.55, 0.3, 0.8).normalized() * d; cam.look_at(c); cam.reset_physics_interpolation()
	print("[flash503] ", s, " at ", b.global_position, " camera ", cam.global_position, " current ", root.get_camera_3d() == cam)
	var row := Image.create(W * AT.size(), H, false, Image.FORMAT_RGB8)
	var F := load("res://scripts/level/flash503/flash503.gd")
	for i in AT.size():
		var tick: int = AT[i]
		if s == "vesk":
			for m in mats: m.emission_energy_multiplier = maxf(0.0, 0.35 - tick / 60.0) / 0.35 * F.vesk_peak(1.6) if tick > 0 else 0.0
		elif tick > 0:
			if tick == 1: F.hit(b)
			var fl := maxf(0.0, 1.0 - tick * (7.0 if s == "cranebot" else 8.0) / 60.0)
			var was := 1.5 if s in ["cranebot", "crew_barricade"] else 2.0
			for m in b.flash_mats: m.emission_energy_multiplier = fl * F.peak(was)
			if fl <= 0.0: F.clear(b, Color(1, 0.9, 0.8) if s == "cranebot" else Color.WHITE)
		await process_frame
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image(); im.convert(Image.FORMAT_RGB8)
		row.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(i * W, 0))
	rows.append(row)
	b.free()
	if pg: pg.free()
