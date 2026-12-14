extends Node
## smoke383 stills (`--smoke383-shots=<prefix>`, dev; with --no-title --no-bots --no-cutscenes --no-capture, a real renderer
## (xvfb + gl_compatibility), --fixed-fps 30, --resolution 1280x720). For each spot in SPOTS (or `--s383-spots=a,b`) Vesk is
## parked out of view beside it (so the vfx76 sweep wakes its plumes), a camera stands across the wind from it and one
## 1280x720 still is saved after the plumes have had time to grow: <prefix>_<spot>.png. Run once with --no-smoke383 for
## the before stills. Quits when done.
const S := preload("res://scripts/level/smoke383/smoke383.gd")
## name: [what to look at, camera offset (across-wind metres, up, along-wind metres)]
## name: [the emitter's nozzle (probe positions), camera distance (m)]
const SPOTS := {
	"chimney": [Vector3(-60.5, 7.9, -0.5), 13.0],      # vfx76 chimney wisp, Roof Gardens
	"vent": [Vector3(-12.0, 8.0, 45.4), 13.0],         # vfx76 vent steam by the plaza
	"stacks": [Vector3(118.0, 13.2, 18.0), 18.0],      # a dock stack (yard_kit smoke)
	"market": [Vector3(-99.6, 1.4, 51.0), 10.0],       # chaos fire smoke under the market roof (lid)
}
var prefix := "s383"
var only := []
var L: Node
var cam: Camera3D

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--smoke383-shots="): prefix = a.substr(17)
		if a.begins_with("--s383-spots="): only = a.substr(13).split(",")
	_run.call_deferred()

func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return

func _run() -> void:
	while Game.player == null or Game.level == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	await _frames(120)
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	cam = Camera3D.new(); cam.fov = 55.0; Game.level.add_child(cam); cam.current = true
	Game.player.visible = false
	var d := S.wdir3()
	var side := Vector3(-d.z, 0, d.x)   # across the wind
	for spot in SPOTS:
		if not only.is_empty() and not only.has(spot): continue
		var at: Vector3 = SPOTS[spot][0]
		var dist: float = SPOTS[spot][1]
		var look := at + Vector3(0, 2.5, 0) + d * 1.5
		Game.player.global_position = at + side * 5.0 + Vector3(0, 0.5, 0)
		cam.global_position = _place(look, side, dist)
		cam.look_at(look)
		for i in 240:      # 8 s for the plumes to grow (the sweep runs at 3 Hz)
			Game.player.global_position = at + side * 5.0 + Vector3(0, 0.5, 0); Game.player.velocity = Vector3.ZERO
			if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
		for e in Game.level.find_children("*", "GeometryInstance3D", true, false):
			if (e is GPUParticles3D or e is CPUParticles3D) and (e as Node3D).global_position.distance_to(at) < 8.0:
				print("[smoke383] near %s: %s %s vis %s emit %s life %.1f" % [spot, e.name, S.classify(e), (e as Node3D).is_visible_in_tree(), e.emitting, e.lifetime])
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		if img.get_width() != 1280: img.resize(1280, 720, Image.INTERPOLATE_BILINEAR)
		img.save_png("%s_%s.png" % [prefix, spot])
		print("[smoke383] still %s -> %s_%s.png" % [spot, prefix, spot])
	get_tree().quit()

## a camera across the wind from `c` (so the drift reads sideways), with a clear line to it
func _place(c: Vector3, side: Vector3, dist: float) -> Vector3:
	var space := get_viewport().world_3d.direct_space_state
	var best := c + side * dist + Vector3(0, 2.0, 0)
	var best_s := -1e9
	for sgn: float in [1.0, -1.0]:
		for k: float in [1.0, 0.75, 1.3]:
			for up: float in [1.0, 3.0, 6.0]:
				for tilt: float in [0.0, 0.4, -0.4]:
					var p := c + (side * sgn).rotated(Vector3.UP, tilt) * dist * k + Vector3(0, up, 0)
					var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(p, c))
					var h2 := space.intersect_ray(PhysicsRayQueryParameters3D.create(p, c + Vector3(0, 3.0, 0)))
					var sc := (10.0 if h.is_empty() else 0.0) + (5.0 if h2.is_empty() else 0.0) - absf(k - 1.0) - up * 0.2 - absf(tilt) - (0.5 if sgn < 0.0 else 0.0)
					if sc > best_s: best_s = sc; best = p
	return best
