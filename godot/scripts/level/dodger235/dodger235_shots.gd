extends Node
## dodger235 stills (`--dodger235-shots=<prefix>`, with xvfb + opengl3, --fixed-fps 30, --no-title --no-cutscenes
## --enemy-test=zone --story-from=<zone> --et-bot): from the first live bot on, one frame every `--d235-gap=` seconds
## (default 1.5), 4 frames in a 2x2 strip (<prefix>.png, 640x360 each), the HUD left on so the crosshair shows.
## Run once with --no-dodger235 for the before strip. Dev only.
var prefix := "d235"
var gap := 1.5
var t := -1.0
var shots: Array = []

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dodger235-shots="): prefix = a.substr(18)
		if a.begins_with("--d235-gap="): gap = float(a.substr(11))

func _process(dt: float) -> void:
	if Game.player == null: return
	if t < 0.0:
		for b in get_tree().get_nodes_in_group("bots"):
			if is_instance_valid(b) and not b.get("dead") and (b as Node3D).global_position.distance_to(Game.player.global_position) < 25.0:
				t = 1.0; print("[dodger235] stills start"); break
		return
	t -= dt
	if t > 0.0: return
	t = gap
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img.resize(640, 360, Image.INTERPOLATE_BILINEAR)
	shots.append(img)
	print("[dodger235] still ", shots.size())
	if shots.size() >= 4:
		var strip := Image.create(640 * 2, 360 * 2, false, Image.FORMAT_RGB8)
		for i in 4: strip.blit_rect(shots[i], Rect2i(0, 0, 640, 360), Vector2i(640 * (i % 2), 360 * (i / 2)))
		strip.save_png(prefix + ".png")
		print("[dodger235] stills -> ", prefix, ".png")
		get_tree().quit()
