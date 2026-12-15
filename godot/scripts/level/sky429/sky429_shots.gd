extends Node
## sky429 stills (`--sky429-shots=<dir>`, xvfb + gl_compatibility + `--draw309-pc --quality=pc --no-title --no-cutscenes --no-bots`).
## Changes nothing in the game. Views of the far world (sky dome, cloud sea and banks, planet and rings, far districts,
## sky traffic) from 8 story-route spots and 4 lookouts, outward from the islands with the horizon a little under the
## middle of the picture:
##   pass A  every view once, as soon as the sky traffic has settled;
##   pass B  every view again 120 s later (game time runs on: drift, traffic, lanes);
##   seq     20 frames 1 s apart at two lookouts (dish_out, pier_out), for frozen layers, loops, pops and flicker.
## Files: <dir>/<pass>_<view>.png and <dir>/seq_<view>_<nn>.png; <dir>/done.txt when finished. `--sky429-only=a,b` keeps
## only those views (passes and sequences).
var L: Node3D
var dir := ""
const F := preload("res://scripts/level/flake265/flake265.gd")

## name: [from (Vesk's spot, camera 2.2 m over it), outward direction (x, z), tilt up in degrees, fov]
const VIEWS := {
	"junk":      [Vector3(0, 0.5, 91), Vector2(0, 1), 4.0, 62.0],
	"plaza":     [Vector3(0, 0.1, 40), Vector2(-0.5, 0.86), 8.0, 62.0],
	"docks":     [Vector3(39, 0.1, 24), Vector2(1, 0.2), 4.0, 62.0],
	"pier_c":    [Vector3(64, 6.1, -38), Vector2(0.8, -0.6), 3.0, 62.0],
	"terrace":   [Vector3(-32, 0.1, 40), Vector2(-1, 0.25), 4.0, 62.0],
	"gardens":   [Vector3(-23, 8.9, -36), Vector2(-0.9, -0.45), 3.0, 62.0],
	"dish":      [Vector3(17, 20.1, -31), Vector2(-0.6, -0.8), 6.0, 62.0],
	"arena":     [Vector3(0, 0.1, -84), Vector2(0.3, -1), 10.0, 62.0],
	"dish_out":  [Vector3(17, 20.1, -31), Vector2(-0.61, -0.79), 10.0, 70.0],    # toward the planet
	"west_out":  [Vector3(-44, 0.1, 40), Vector2(-1, 0.1), 0.0, 70.0],
	"pier_out":  [Vector3(64, 6.1, -38), Vector2(1, 0.15), 0.0, 70.0],
	"junk_out":  [Vector3(20, 0.5, 110), Vector2(0.5, 0.86), -4.0, 70.0],
}
const SEQ := ["dish_out", "pier_out"]

var only: Array = []

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sky429-only="): only = Array(a.get_slice("=", 1).split(","))
	DirAccess.make_dir_recursive_absolute(dir)
	_run.call_deferred()

func _want(n: String) -> bool:
	return only.is_empty() or only.has(n)

func _cam() -> Camera3D:
	var cam: Camera3D = get_node_or_null("ShotCam")
	if cam == null:
		cam = Camera3D.new(); cam.name = "ShotCam"; add_child(cam)
		cam.far = 4000.0
	return cam

func _place(v: String) -> void:
	var s: Array = VIEWS[v]
	var spot: Vector3 = s[0]
	var o := Vector3((s[1] as Vector2).x, 0, (s[1] as Vector2).y).normalized()
	var pl = Game.player
	pl.global_position = spot + Vector3(0, -30, 0)     # out of the picture with whatever rides on him (physics off)
	var cam := _cam()
	cam.fov = s[3]; cam.current = true
	cam.global_position = spot + Vector3(0, 2.2, 0) - o * 3.0
	var up := tan(deg_to_rad(float(s[2])))
	cam.look_at(cam.global_position + o * 100.0 + Vector3(0, up * 100.0, 0))

func _save(path: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)

func _wait(sec: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < sec * 1000.0:
		if not await F.frame(self): return false
	return true

func _run() -> void:
	for i in 4000:
		if not await F.frame(self): return
		var S0: Node = L.get_node_or_null("Sky208")
		if i > 120 and (S0 == null or S0.stats.ready): break
	if not await _wait(2.0): return
	var pl = Game.player
	pl.set_physics_process(false); Game.input_locked = true
	for pass_ in ["A", "B"]:
		if pass_ == "B":
			if not await _wait(120.0): return
		for v in VIEWS:
			if not _want(v): continue
			_place(v)
			if not await _wait(1.0): return
			await _save("%s/%s_%s.png" % [dir, pass_, v])
			print("[sky429shots] %s %s" % [pass_, v])
	for v in SEQ:
		if not _want(v): continue
		_place(v)
		if not await _wait(1.0): return
		for k in 20:
			await _save("%s/seq_%s_%02d.png" % [dir, v, k])
			if not await _wait(1.0): return
		print("[sky429shots] seq %s" % v)
	var f := FileAccess.open(dir + "/done.txt", FileAccess.WRITE); f.store_string("done\n"); f.close()
	get_tree().quit(0)
