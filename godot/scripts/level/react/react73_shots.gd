extends Node
## `--react73-shots=<prefix>` (xvfb, gl_compatibility, with --no-cutscenes --no-bots): stills of an awning mid-dip, a chime ringing,
## a pot popping and garden leaves. Dev helper for react73.
var R: Node3D
var prefix := ""

func _ready() -> void:
	_run.call_deferred()

func _wait(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return

func _snap(scene: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, scene])
	print("[react73-shots] saved ", scene)

func _face(dir: Vector3) -> void:
	Game.cam.yaw = atan2(dir.x, dir.z)
	Game.player.face_yaw = atan2(dir.x, dir.z)
	if Game.cam.has_method("snap"): Game.cam.snap(Game.player)

func _pick(kind: String, near: Vector3) -> Dictionary:
	var best := {}; var bd := 1e9
	for it in R.items:
		if it.kind != kind: continue
		var d: float = (it.home as Vector3).distance_to(near)
		if d < bd: bd = d; best = it
	return best

func _run() -> void:
	for i in 900:
		if R.stats.ready: break
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	var pl = Game.player
	pl.set_physics_process(false); Game.input_locked = true
	for scene in [["awning", Vector3(-70, 0, 40)], ["chime", Vector3(-70, 0, 40)], ["pot", Vector3(-70, 0, 40)], ["leaf", Vector3(-60, 8.8, -5)]]:
		var it: Dictionary = _pick("pot" if scene[0] == "leaf" else scene[0], scene[1])
		if it.is_empty(): continue
		var h: Vector3 = it.home
		var dir := Vector3(0, 0, 1)
		if it.has("h"): dir = ((it.h as Node3D).global_transform.basis * Vector3(0, 0, -1)).normalized()
		pl.global_position = h - dir * 3.5 + Vector3(0, -(h.y - it.floor_y) + 0.1, 0)
		_face(dir)
		await _wait(40)
		for i in 26:
			pl.global_position += dir * 0.3
			pl.velocity = dir * 14.0; pl.grounded = true; pl.dash_t = 0.1; pl.since_dash = 0.0
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
			if i == 14: await _snap(scene[0])
	get_tree().quit()
