extends Node
## impactfx336 stills (`--impactfx336-shots=dir`, xvfb GL): for each case a fixed camera looks at a spot, a real blaster bolt
## (combat's bolt list) is fired into it, and frames 3, 8 and 16 after the hit are saved side by side as <dir>/<case>.png.
## Run once with and once without `--no-impactfx336` (`--impactfx336-tag=before|after` goes into the file name).
## Cases: name:x,y,z:nx,ny,nz (the hit spot and its outward normal). `--impactfx336-wrench` swings the wrench at it instead.
const CASES := [
	"tree:-51.3,10.1,-13.0:-1,0,0", "gardens_brass:-50.6,8.9,-6.3:0,0,1", "docks_steel:60.4,0.5,16.1:0,0,1",
	"junk_tank:-18.0,1.2,117.3:1,0,0", "mast_cloth:51.6,25.4,-69.4:0,0,1", "fountain:FOUNTAIN",
]
var dir := "/tmp"
var tag := "x"
var cam: Camera3D

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--impactfx336-shots="): dir = a.substr(20)
		if a.begins_with("--impactfx336-tag="): tag = a.substr(18)
	_run.call_deferred()

func _run() -> void:
	var F := preload("res://scripts/level/flake265/flake265.gd")
	var t := 0.0
	while t < 20.0:
		if not await F.frame(self): return
		t += get_process_delta_time()
	Game.player.set_physics_process(false)
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	cam = Camera3D.new(); add_child(cam); cam.fov = 55.0; cam.current = true
	var wrench := OS.get_cmdline_user_args().has("--impactfx336-wrench")
	var only := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--impactfx336-only="): only = a.substr(19)
	for cs in CASES:
		var f: PackedStringArray = cs.split(":")
		if only != "" and not only.split(",").has(f[0]): continue
		var p: Vector3; var n: Vector3
		if f[1] == "FOUNTAIN":
			var S218 := preload("res://scripts/level/splash218/splash218.gd")
			p = Vector3(S218.C.x + (S218.R_IN + S218.R_OUT) * 0.5, S218.FLOOR, S218.C.z); n = Vector3.UP
		else:
			var a := f[1].split(","); var b := f[2].split(",")
			p = Vector3(float(a[0]), float(a[1]), float(a[2])); n = Vector3(float(b[0]), float(b[1]), float(b[2])).normalized()
		var side := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.FORWARD).normalized()
		cam.global_position = p + n * 2.6 + side * 1.2 + Vector3(0, 0.7, 0)
		if f[1] == "FOUNTAIN": cam.global_position = p + Vector3(2.6, 2.2, 1.0)
		cam.look_at(p, Vector3.UP)
		Game.player.global_position = p + n * 1.2 - Vector3(0, 0.9, 0) if wrench else Vector3(0, -400, 0)
		for i in 20: await get_tree().process_frame
		if wrench:
			Game.combat.melee(Game.player.global_position, -n, 1)
		else:
			var nd := Node3D.new(); Game.combat.add_child(nd)
			nd.global_position = p + n * 2.0 + Vector3(0, 0.05, 0)
			var v := (p - nd.global_position).normalized() * 60.0
			Game.combat.bolts.append({ node = nd, vel = v, life = 0.5, dmg = 1.0, wpn = "arc_lancer", kind = "bolt", pierce = 0, o = nd.global_position })
		var imgs: Array = []
		var fr := 0
		while fr < 18:
			await RenderingServer.frame_post_draw
			fr += 1
			if fr in [4, 9, 17]: imgs.append(get_viewport().get_texture().get_image())
		var w: int = imgs[0].get_width(); var h: int = imgs[0].get_height()
		var out := Image.create(w * 3, h, false, imgs[0].get_format())
		for i in 3: out.blit_rect(imgs[i], Rect2i(0, 0, w, h), Vector2i(w * i, 0))
		out.save_png("%s/%s_%s.png" % [dir, f[0], tag])
		var sp = preload("res://scripts/level/splash218/splash218.gd").inst
		print("[impactfx336] still %s %s  impactfx336 %s  splash218 %s" % [f[0], tag, preload("res://scripts/level/impactfx336/impactfx336.gd").stats, sp.stats if sp else "-"])
	get_tree().quit()
