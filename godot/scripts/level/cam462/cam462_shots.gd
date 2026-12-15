extends Node
## cam462 stills (`--cam462-shots=<prefix>`, xvfb, with --enemy-test=boss --et-god): Vesk parked in the boss arena, a still
## camera behind his head at 1.5 / 1.0 / 0.7 / 0.5 / 0.35 / 0.2 m from the dome (straight behind, and from the side at 45
## deg), pinned in frame_pre_draw so the rig can't move it. Saves <prefix>_<case>.png and prints "[cam462-shot] case dark
## mean" (dark: share of pixels under 40 grey in the middle 60% of the picture). Compare with --no-cam462. Quits.
var _pre := ""
var _cam: Camera3D
var _xf := Transform3D()

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cam462-shots="): _pre = a.substr(15)
	if _pre != "": _run.call_deferred()

func _pin() -> void:
	if _cam and is_instance_valid(_cam):
		_cam.current = true; _cam.global_transform = _xf

func _wait(n: int) -> void:
	for i in n: await get_tree().process_frame

func _run() -> void:
	await _wait(240)
	var pl: Node3D = Game.player
	pl.global_position = Vector3(0, 0.1, -100); pl.velocity = Vector3.ZERO
	if "input_locked" in Game: Game.input_locked = true
	await _wait(60)
	_cam = Camera3D.new(); _cam.fov = 62.0; _cam.near = 0.05
	Game.level.add_child(_cam)
	RenderingServer.frame_pre_draw.connect(_pin)
	if Game.hud: Game.hud.visible = false
	var sk := pl.find_child("Skeleton3D", true, false) as Skeleton3D
	var dome := pl.find_child("Dome", true, false) as Node3D
	for side in [0.0, 45.0]:
		for d in [1.0, 0.6, 0.4, 0.25]:
			pl.velocity = Vector3.ZERO
			var hc: Vector3 = dome.global_position if dome else pl.global_position + Vector3(0, 1.6, 0)
			var back: Vector3 = pl.global_basis.z.normalized()
			back = back.rotated(Vector3.UP, deg_to_rad(side))
			var at: Vector3 = hc + back * (d + 0.24) + Vector3(0, 0.12, 0)
			_xf = Transform3D(Basis.looking_at(hc + (-back) * 4.0 + Vector3(0, 0.2, 0) - at), at)
			_pin()
			await _wait(8)
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			var w := img.get_width(); var h := img.get_height()
			var dark := 0; var n := 0; var sum := 0.0
			for y in range(int(h * 0.2), int(h * 0.8), 4):
				for x in range(int(w * 0.2), int(w * 0.8), 4):
					var g := img.get_pixel(x, y).get_luminance() * 255.0
					sum += g; n += 1
					if g < 40.0: dark += 1
			var nm := "%s_%d_%03d" % [_pre, int(side), int(d * 100)]
			img.save_png(nm + ".png")
			print("[cam462-shot] side %d d %.2f dark %.2f mean %.0f faded %s" % [int(side), d, float(dark) / n, sum / n, str(Game.level.get_node_or_null("Cam462") != null)])
	get_tree().quit()
