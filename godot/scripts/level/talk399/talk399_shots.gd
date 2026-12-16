extends Node
## talk399 stills (`--talk399-shots=<dir> --talk399-spots=x,y,z;... --talk399-tag=before|after`, xvfb GL with --draw309-pc,
## --no-cam-recenter and --fixed-fps 30): for each spot (a chat group's middle), the gameplay camera (the player's "close"
## distance) stands behind Vesk, DIST m off to one side of the pair, turned OFF degrees so the pair is beside him; after 2 s, three frames 1.5 s apart
## are saved side by side as <dir>/<i>_<tag>.png (the turns, the heads and the hands over about 3 s).
var dir := "/tmp"
var tag := "x"
var spots: Array = []
const DIST := 5.0
const OFF := -17.0
const LOG := preload("res://scripts/level/talk399/talk399_log.gd")

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--talk399-shots="): dir = a.substr(16)
		elif a.begins_with("--talk399-tag="): tag = a.substr(14)
		elif a.begins_with("--talk399-spots="):
			for s in a.substr(16).split(";"):
				var v := s.split(",")
				if v.size() == 3: spots.append(Vector3(float(v[0]), float(v[1]), float(v[2])))
	_run.call_deferred()

func _wait(s: float) -> bool:
	var t := 0.0
	while t < s:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return false
		t += get_process_delta_time()
		preload("res://scripts/level/afk301/afk301.gd").last_input = preload("res://scripts/level/afk301/afk301.gd").now()
	return true

func _run() -> void:
	get_viewport().disable_3d = true
	if not await _wait(40.0): return
	if OS.get_cmdline_user_args().has("--talk399-complete"):
		for nm in ["Life70", "Life102"]:
			var lv = Game.level.get_node_or_null(nm)
			if lv == null or not "gated" in lv: continue
			for it in lv.gated: Game.data.completed["%s:%s" % [Game.data.level, it.zone]] = true
	if not await _wait(5.0): return
	get_viewport().disable_3d = false
	var pl = Game.player
	var i := 0
	for sp in spots:
		i += 1
		pl.global_position = sp + Vector3(0, 0.1, 7.0); pl.velocity = Vector3.ZERO; pl.reset_physics_interpolation()
		if not await _wait(2.0): return
		var mem: Array = []
		for c in LOG.chatters(get_tree()):
			if (c[0] as Node3D).global_position.distance_to(sp) < 3.0 and (c[0] as Node3D).is_visible_in_tree(): mem.append(c[0])
		if mem.size() < 2: print("[talk399] still %d: no pair at %s" % [i, sp]); continue
		var a: Vector3 = (mem[0] as Node3D).global_position; var b: Vector3 = (mem[1] as Node3D).global_position
		var mid := (a + b) * 0.5
		var ax := (b - a); ax.y = 0; ax = ax.normalized().cross(Vector3.UP)
		# Vesk stands DIST m off to one side of the pair; the camera orbits him, so it turns OFF degrees past the pair and
		# the pair sits beside him in the frame instead of behind him
		var at := mid + ax * DIST
		var look := (mid - at).normalized().rotated(Vector3.UP, deg_to_rad(OFF))
		var yaw := atan2(look.x, look.z)
		pl.global_position = at + Vector3(0, 0.1, 0); pl.velocity = Vector3.ZERO; pl.reset_physics_interpolation()
		Game.cam.user_boom = -0.8
		Game.cam.yaw = yaw; pl.face_yaw = yaw
		if not await _wait(2.0): return
		var imgs: Array = []
		for k in 3:
			await RenderingServer.frame_post_draw
			imgs.append(get_viewport().get_texture().get_image())
			if k < 2 and not await _wait(1.5): return
		var w: int = imgs[0].get_width(); var h: int = imgs[0].get_height()
		var o := Image.create(w * 3, h, false, imgs[0].get_format())
		for k in 3: o.blit_rect(imgs[k], Rect2i(0, 0, w, h), Vector2i(w * k, 0))
		o.save_png("%s/%02d_%s.png" % [dir, i, tag])
		print("[talk399] still %d at %s" % [i, mid])
	get_tree().quit()
