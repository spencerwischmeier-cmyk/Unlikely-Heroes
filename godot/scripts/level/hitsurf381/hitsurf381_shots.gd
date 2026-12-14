extends Node
## hitsurf381 stills (`--hitsurf381-shots=dir --hitsurf381-tag=before|after`, xvfb GL with --draw309-pc): for each case a fixed
## camera looks at a spot, a real Arc Lancer bolt (combat's bolt list) is fired into it, and frames 4 and 9 after the hit plus
## frame 30 (the scorch mark, if any) are saved side by side as <dir>/<case>_<tag>.png.
## Cases: name:x,y,z:nx,ny,nz (the hit spot and its outward normal).
const CASES := [
	"docks_lamp_globe:101.0,0.2,10.1:1,0,0", "junk_retrofit:-13.2,0.5,112.9:0,0,-1", "gardens_lawn:-60.5,8.8,-4.0:0,1,0",
	"plaza_glow_strip:-11.0,0.9,14.0:1,0,0", "plaza_post_curve:22.0,0.5,25.9:0.75,0,-0.66",
]
var dir := "/tmp"
var tag := "x"
var cam: Camera3D

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hitsurf381-shots="): dir = a.substr(19)
		if a.begins_with("--hitsurf381-tag="): tag = a.substr(17)
	_run.call_deferred()

func _run() -> void:
	var F := preload("res://scripts/level/flake265/flake265.gd")
	get_viewport().disable_3d = true      # (llvmpipe draws the whole level at ~1 fps: no 3D while the level settles)
	var t := 0.0
	while t < 26.0:
		if not await F.frame(self): return
		t += get_process_delta_time()
	var H := preload("res://scripts/level/hitsurf381/hitsurf381.gd")
	while H.ON and not H.ready: await get_tree().process_frame
	Game.player.set_physics_process(false)
	Game.player.global_position = Vector3(0, -400, 0)
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	cam = Camera3D.new(); add_child(cam); cam.fov = 50.0; cam.far = 40.0; cam.current = true
	get_viewport().disable_3d = false
	var only := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--hitsurf381-only="): only = a.substr(18)
	for cs in CASES:
		var f: PackedStringArray = cs.split(":")
		if only != "" and not only.split(",").has(f[0]): continue
		var a := f[1].split(","); var b := f[2].split(",")
		var p := Vector3(float(a[0]), float(a[1]), float(a[2])); var n := Vector3(float(b[0]), float(b[1]), float(b[2])).normalized()
		var side := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.FORWARD).normalized()
		cam.global_position = p + n * 2.2 + side * 1.1 + Vector3(0, 0.6, 0)
		cam.look_at(p, Vector3.UP)
		for i in 8: await get_tree().process_frame
		var nd := Node3D.new(); Game.combat.add_child(nd)
		nd.global_position = p + n * 2.0 + side * 0.3
		var v := (p - nd.global_position).normalized() * 60.0
		Game.combat.bolts.append({ node = nd, vel = v, life = 0.5, dmg = 1.0, wpn = "arc_lancer", kind = "bolt", pierce = 0, o = nd.global_position })
		var imgs: Array = []
		var fr := 0
		while fr < 31:
			await RenderingServer.frame_post_draw
			fr += 1
			if fr in [4, 9, 30]: imgs.append(get_viewport().get_texture().get_image())
		var w: int = imgs[0].get_width(); var h: int = imgs[0].get_height()
		var out := Image.create(w * 3, h, false, imgs[0].get_format())
		for i in 3: out.blit_rect(imgs[i], Rect2i(0, 0, w, h), Vector2i(w * i, 0))
		out.save_png("%s/%s_%s.png" % [dir, f[0], tag])
		print("[hitsurf381] still %s %s  %s" % [f[0], tag, H.stats])
	get_tree().quit()
