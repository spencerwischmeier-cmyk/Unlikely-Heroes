extends Node
## aa280 shots (`--aa280-shots=<dir>`, xvfb compat with --aa280-force or --no-aa280, plus --no-title --no-bots
## --no-cutscenes --no-capture): for each spot, a camera of its own stands 3.2 m up in a zone looking along a heading,
## waits for the level to settle, then saves 3 frames while panning slowly (0.15 deg a frame), so crawl and sparkle
## show as differences between frames. Files: <dir>/<spot>_<tag>_<n>.png, tag = on/off.
const SPOTS := [["gardens", 0.0], ["gardens", 180.0], ["docks", 90.0], ["junkyard", 0.0], ["mast", 270.0]]
var dir := ""
var tag := "on"
var cam: Camera3D
var si := 0
var f := 0
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--aa280-shots="): dir = a.get_slice("=", 1)
		if a == "--no-aa280": tag = "off"
func _process(_dt: float) -> void:
	if Game.level == null or not ("zones" in Game.level): return
	if cam == null:
		cam = Camera3D.new(); cam.fov = 70.0; cam.far = 4000.0; add_child(cam); cam.current = true
		_place()
	f += 1
	cam.current = true
	if f > 150: cam.rotate_y(deg_to_rad(0.15))
	if f in [150, 156, 162]:
		await RenderingServer.frame_post_draw
		var path := "%s/%s%d_%s_%d.png" % [dir, SPOTS[si][0], si, tag, (f - 150) / 6]
		get_viewport().get_texture().get_image().save_png(path)
		print("[aa280] shot ", path)
	if f > 162:
		si += 1; f = 60
		if si >= SPOTS.size(): get_tree().quit(); return
		_place()
func _place() -> void:
	for z in Game.level.zones:
		if String(z.id) == SPOTS[si][0]:
			var r: Rect2 = z.rect
			cam.global_position = Vector3(r.get_center().x, float(z.get("y", 0.0)) + 3.2, r.get_center().y)
			cam.rotation = Vector3(deg_to_rad(-6.0), deg_to_rad(SPOTS[si][1]), 0.0)
			return
