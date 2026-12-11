extends Node
## mach230 frame strips (`--mach230-shots=<prefix>`, with --no-title --no-bots --no-cutscenes --no-capture, a real renderer
## (xvfb + opengl3), --fixed-fps 30). Each spot is a fixed camera (eye -> look-at); it stands Vesk (hidden) under the camera so
## everything there is awake, waits, then saves FRAMES frames GAP physics frames apart side by side: <prefix>_<spot>.png.
## Run once with --no-mach230 for the before strip. `--m230-spots=a,b` picks spots; `--m230-cam=name:ex,ey,ez:tx,ty,tz` adds one.
const SPOTS := {
	"depot7": [Vector3(46.0, 15.0, 32.0), Vector3(61.0, 8.0, 42.0)],     # the dock crane over Depot 7's west yard
	"docks": [Vector3(46.0, 9.0, 54.0), Vector3(62.0, 7.0, 40.0)],      # Pier A looking into the depot
	"turbines": [Vector3(70.0, 9.0, 20.0), Vector3(74.0, 6.0, 38.0)],  # the first story turbine (77, 35), the crane on the right
}
const FRAMES := 5
var GAP := 60            # physics frames between strip frames (2 s at 30 fps): crane slews are slow
var prefix := "m230"
var only := []
var extra := {}
var cam: Camera3D

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mach230-shots="): prefix = a.substr(16)
		if a.begins_with("--m230-spots="): only = a.substr(13).split(",")
		if a.begins_with("--m230-gap="): GAP = int(a.substr(11))
		if a.begins_with("--m230-cam="):
			var p := a.substr(11).split(":")
			extra[p[0]] = [_v(p[1]), _v(p[2])]
	_run.call_deferred()

func _v(s: String) -> Vector3:
	var f := s.split(",")
	return Vector3(float(f[0]), float(f[1]), float(f[2]))

func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return

func _run() -> void:
	while Game.player == null or Game.level == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	await _frames(150)
	var L = Game.level
	for c in get_tree().root.find_children("*", "CanvasLayer", true, false): (c as CanvasLayer).visible = false
	cam = Camera3D.new(); cam.fov = 60.0; L.add_child(cam); cam.current = true
	Game.player.visible = false
	Game.player.set_physics_process(false)
	var spots := SPOTS.duplicate()
	spots.merge(extra, true)
	for spot in spots:
		if not only.is_empty() and not only.has(spot) and not extra.has(spot): continue
		var e: Vector3 = spots[spot][0]; var t: Vector3 = spots[spot][1]
		Game.player.global_position = e.lerp(t, 0.5) + Vector3(0, 0.5, 0)
		cam.look_at_from_position(e, t)
		await _frames(60)
		var strip := Image.create(640 * FRAMES, 360, false, Image.FORMAT_RGB8)
		for f in FRAMES:
			await RenderingServer.frame_post_draw
			var img := get_viewport().get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			img.resize(640, 360, Image.INTERPOLATE_BILINEAR)
			strip.blit_rect(img, Rect2i(0, 0, 640, 360), Vector2i(640 * f, 0))
			await _frames(GAP)
		strip.save_png("%s_%s.png" % [prefix, spot])
		print("[mach230] strip %s -> %s_%s.png" % [spot, prefix, spot])
	get_tree().quit()
