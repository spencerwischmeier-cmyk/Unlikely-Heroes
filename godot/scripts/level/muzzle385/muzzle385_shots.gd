extends Node
## muzzle385 stills (`--muzzle385-shots=dir --muzzle385-tag=before|after`, xvfb GL with --draw309-pc and --fixed-fps 144,
## --liberate=all --no-bots --at=pz_busker): the game's own camera. Cases: "turn" (Arc Lancer firing while the camera swings
## 340 deg/s), "run" (Scatter Bloom strafing), "wall" (Arc Lancer with Vesk against a wall). After 0.6 s of each, the next shot's
## first three drawn frames are saved side by side as <dir>/<case>_<tag>.png.
const CASES := [["turn", "arc_lancer"], ["run", "scatter_bloom"], ["wall", "arc_lancer"]]
var dir := "/tmp"
var tag := "x"
var drv: Node

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--muzzle385-shots="): dir = a.substr(18)
		if a.begins_with("--muzzle385-tag="): tag = a.substr(16)
	_run.call_deferred()

func _run() -> void:
	get_viewport().disable_3d = true
	var gt := 0.0
	while gt < 40.0:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
		gt += get_process_delta_time()
	get_viewport().disable_3d = false
	var c = Game.combat; var pl = Game.player
	for id in c.ORDER: Game.data.unlocked[id] = true
	c._load_weapons()
	var home: Vector3 = pl.global_position
	drv = load("res://scripts/level/muzzle385/muzzle385_drive.gd").new()
	drv.home = home
	for cs in CASES:
		c.equip(cs[1]); c.heat = 0.0; c.overheated = false
		pl.global_position = home; pl.velocity = Vector3.ZERO; pl.reset_physics_interpolation()
		if cs[0] == "wall": drv._to_wall(pl)
		for i in 10: await get_tree().process_frame
		var t := 0.0
		var shot0: int = c.feel.flashes_shown
		var imgs: Array = []
		while imgs.size() < 3 and t < 6.0:
			var dt := get_process_delta_time()
			t += dt
			Input.action_press("fire")
			if cs[0] == "turn": Game.cam.yaw += deg_to_rad(340.0) * dt
			if cs[0] == "run": Input.action_press("move_right")
			await RenderingServer.frame_post_draw
			if t > 0.6 and (imgs.size() > 0 or c.feel.flashes_shown > shot0 + 2):
				imgs.append(get_viewport().get_texture().get_image())
		for a in ["fire", "move_right"]: Input.action_release(a)
		if imgs.size() == 3:
			var w: int = imgs[0].get_width(); var h: int = imgs[0].get_height()
			var out := Image.create(w * 3, h, false, imgs[0].get_format())
			for i in 3: out.blit_rect(imgs[i], Rect2i(0, 0, w, h), Vector2i(w * i, 0))
			out.save_png("%s/%s_%s.png" % [dir, cs[0], tag])
		print("[muzzle385] still %s %s frames %d" % [cs[0], tag, imgs.size()])
		for i in 30: await get_tree().process_frame
	drv.free()
	get_tree().quit()
