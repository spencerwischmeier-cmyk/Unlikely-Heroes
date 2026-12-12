extends Node
## sway300 stills (`--sway300-shots=<prefix>` with `--sway300-spots=name@x,y,z@dist[;name@...]`, --no-title --no-bots
## --no-cutscenes --no-capture, a real renderer: xvfb + gl_compatibility, --fixed-fps 30). For each spot (a pass-through
## point from the probe) a camera stands `dist` m off with a clear view of it and saves 3 frames 0.6 s apart side by side:
## <prefix>_<name>.png (each frame 800x600). Run once with --no-sway300 for the before strip. Quits when done.
const FRAMES := 3
const GAP := 18
var prefix := "sway300"
var spots: Array = []
var cam: Camera3D

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--sway300-shots="): prefix = a.substr(16)
		if a.begins_with("--sway300-spots="):
			for s in a.substr(16).split(";"):
				var p := s.split("@")
				if p.size() < 3: continue
				var c := p[1].split(",")
				spots.append([p[0], Vector3(float(c[0]), float(c[1]), float(c[2])), float(p[2]), (p[3] if p.size() > 3 else "")])
	_run.call_deferred()

func _frames(n: int) -> bool:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return false
	return true

func _run() -> void:
	while Game.player == null or Game.level == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	if not await _frames(200): return
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	cam = Camera3D.new(); cam.fov = 40.0; cam.near = 0.05; Game.level.add_child(cam); cam.current = true
	for sp in spots:
		var at: Vector3 = sp[1]
		Game.player.global_position = at + Vector3(0, 0.3, 4)     # bring the area awake (life, lights)
		Game.player.visible = false
		_place(at, sp[2], sp[3])
		if not await _frames(45): return
		var strip := Image.create(800 * FRAMES, 600, false, Image.FORMAT_RGB8)
		for f in FRAMES:
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			var w := img.get_width(); var h := img.get_height()
			var cw := int(h * 4.0 / 3.0)
			img = img.get_region(Rect2i((w - cw) / 2, 0, cw, h))
			img.resize(800, 600, Image.INTERPOLATE_BILINEAR)
			strip.blit_rect(img, Rect2i(0, 0, 800, 600), Vector2i(800 * f, 0))
			if not await _frames(GAP): return
		strip.save_png("%s_%s.png" % [prefix, sp[0]])
		print("[sway300] strip %s at %s -> %s_%s.png" % [sp[0], at, prefix, sp[0]])
	get_tree().quit()

## `dist` m off, a little above, from the side with a clear line to the point (dir "x+", "z-"... forces a side)
func _place(c: Vector3, dist: float, side: String) -> void:
	var space := get_viewport().world_3d.direct_space_state
	var best_p := c + Vector3(dist, 0.6, 0); var best_s := -1.0
	for i in 16:
		var a := TAU * i / 16.0
		var d := Vector3(cos(a), 0, sin(a))
		if side != "":
			var want := Vector3(1 if side.begins_with("x+") else -1 if side.begins_with("x-") else 0, 0, 1 if side.begins_with("z+") else -1 if side.begins_with("z-") else 0)
			if d.dot(want) < 0.7: continue
		for up: float in [0.3, 1.0, 2.0]:
			var p := c + d * dist + Vector3(0, up, 0)
			var q := PhysicsRayQueryParameters3D.create(p, c)
			var h := space.intersect_ray(q)
			var clear := h.is_empty() or (h.position as Vector3).distance_to(c) < 0.6
			var s := (10.0 if clear else 0.0) - absf(up - 1.0) * 0.2
			if s > best_s: best_s = s; best_p = p
	cam.global_position = best_p
	cam.look_at(c)
