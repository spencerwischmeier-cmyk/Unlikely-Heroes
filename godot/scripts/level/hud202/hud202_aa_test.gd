extends SceneTree
## hud202 debug: draws a strip of HUD kit pieces (badges, panels, icons, keycaps, text) with the root's 2D MSAA off,
## then 4x, and saves both stills, so the anti-aliasing can be checked without loading the level (the full level
## does not fit a software Vulkan renderer on the cloud box).
## Run: godot --path . --rendering-method forward_plus --resolution 1920x1080 --script res://scripts/level/hud202/hud202_aa_test.gd -- --out=/tmp/aa_
var out := "/tmp/hud202_aa_"
var c: Control

func _initialize() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--out="): out = a.substr(6)
	c = Control.new(); c.size = Vector2(1600, 900)
	c.draw.connect(_draw)
	root.add_child(c)
	_run.call_deferred()

func _draw() -> void:
	c.draw_rect(Rect2(0, 0, 1600, 900), Color(0.35, 0.45, 0.55))
	var f: Font = load("res://fonts/LilitaOne-Regular.ttf")
	c.draw_string_outline(f, Vector2(60, 220), "HULL 8/8  SPROCKETS", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, 6, Color(0.02, 0.03, 0.08))
	c.draw_string(f, Vector2(60, 220), "HULL 8/8  SPROCKETS", HORIZONTAL_ALIGNMENT_LEFT, -1, 32, Color(0.4, 1, 0.85))
	c.draw_circle(Vector2(120, 90), 50, Color(0.1, 0.2, 0.3))
	c.draw_arc(Vector2(120, 90), 56, 0.3, TAU - 0.3, 48, Color(0.3, 0.9, 0.8), 8)
	var pts := PackedVector2Array()
	for k in 16:
		var a := TAU * k / 16.0
		pts.append(Vector2(320, 90) + Vector2(cos(a), sin(a)) * (44.0 if k % 2 == 0 else 30.0))
	c.draw_colored_polygon(pts, Color(1, 0.8, 0.3))
	var r := PackedVector2Array([Vector2(440, 50), Vector2(760, 40), Vector2(740, 130), Vector2(420, 140)])
	c.draw_colored_polygon(r, Color(0.1, 0.15, 0.3))
	c.draw_polyline(r + PackedVector2Array([r[0]]), Color(0.3, 0.9, 0.8), 4)

func _run() -> void:
	for mode in [Viewport.MSAA_DISABLED, Viewport.MSAA_4X]:
		root.msaa_2d = mode
		c.queue_redraw()
		for i in 6: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png(out + ("off" if mode == Viewport.MSAA_DISABLED else "4x") + ".png")
		print("[hud202-aa] saved ", mode)
	quit()
