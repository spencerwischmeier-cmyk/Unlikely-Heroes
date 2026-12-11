extends Node
## zfight240 stills (`--zfight240-shots=<prefix>`, run under xvfb with the GL renderer): five views of the worst
## spots the probe found. Each view is shot twice, the second time with the camera moved SHIFT m sideways; the
## log prints how many pixels in the middle third changed by more than 40 (of 255) between the two. Z-fighting
## and decals that swap order flicker under the smallest move, so that count drops when they are fixed (the
## camera move itself changes some pixels too: compare before with after, not with zero).

const SHIFT := 0.05
const VIEWS := [
	["viaduct", Vector3(-22.0, -3.0, 96.0), Vector3(-4.3, -6.2, 92.8)],
	["junk_decals", Vector3(-3.0, 3.5, 116.0), Vector3(-7.1, 0.1, 122.3)],
	["plaza_decals", Vector3(-4.0, 3.5, 11.0), Vector3(-9.2, 0.0, 16.7)],
	["arena_cracks", Vector3(14.0, 4.0, -135.0), Vector3(8.0, 0.0, -141.0)],
	["plaza_deck", Vector3(-12.0, 9.0, 50.0), Vector3(-19.3, 4.6, 43.2)],
]
var prefix := ""
var t := 0.0
var started := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--zfight240-shots="): prefix = a.substr(18)

func _process(dt: float) -> void:
	t += dt
	if started or t < 16.0: return
	var b = Game.main.get_node_or_null("ZzzBatcher") if Game.main else null
	if b != null and "done" in b and not b.done and t < 240.0: return
	started = true
	_run()

func _run() -> void:
	var cam := Camera3D.new(); cam.fov = 55.0; cam.far = 2000.0
	get_parent().add_child(cam)
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--zfight240-only="): only = a.substr(17)
	for v in VIEWS:
		if only != "" and v[0] != only: continue
		if Game.player:
			Game.player.global_position = (v[2] as Vector3) + Vector3(0, 0.5, 0) + ((v[1] as Vector3) - (v[2] as Vector3)).normalized() * 3.0
		var imgs: Array = []
		for k in 2:
			var side := ((v[2] as Vector3) - (v[1] as Vector3)).cross(Vector3.UP).normalized()
			cam.look_at_from_position((v[1] as Vector3) + side * SHIFT * k, v[2])
			cam.current = true
			for f in 20:
				if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
			await RenderingServer.frame_post_draw
			imgs.append(get_viewport().get_texture().get_image())
		(imgs[0] as Image).save_png("%s_%s.png" % [prefix, v[0]])
		print("[zfight240] shot %s: %d pixels changed in the middle third after a %.2f m camera move" % [v[0], _diff(imgs[0], imgs[1]), SHIFT])
	get_tree().quit()

func _diff(a: Image, b: Image) -> int:
	var w := a.get_width(); var h := a.get_height()
	var n := 0
	for y in range(h / 3, 2 * h / 3, 2):
		for x in range(w / 3, 2 * w / 3, 2):
			var ca := a.get_pixel(x, y); var cb := b.get_pixel(x, y)
			if absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b) > 0.47: n += 1
	return n
