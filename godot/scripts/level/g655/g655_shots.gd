extends "res://scripts/level_skyharbor.gd"
## g655 bench (dev, g655_shots.tscn): a loading bay with its frame and deck edge, and the docks' cranes, in the level's light:
##   xvfb-run -a godot --path godot res://scripts/level/g655/g655_shots.tscn -- --no-load246 --no-load312 --quality=pc --shots=<file.png> [--no-g655]
class Life extends Node3D:
	var sprockets := []; var buttons := []; var blinkers := []; var belts := []; var riders := []; var doors := []; var loopers := []; var cranes := []; var spinners := []
const W := 640
const H := 400
func _physics_process(_dt: float) -> void: pass
func _ready() -> void:
	var file := "/tmp/g655.png"
	for a in OS.get_cmdline_user_args(): if a.begins_with("--shots="): file = a.get_slice("=", 1)
	RenderingServer.render_loop_enabled = false
	get_window().size = Vector2i(W, H)
	var Mn = load("res://scripts/main.gd").new()
	Mn._build_environment()
	for c in Mn.get_children(): Mn.remove_child(c); add_child(c)
	(Mn.env as Environment).sdfgi_enabled = false; (Mn.env as Environment).volumetric_fog_enabled = false
	Mn.free()
	Game.level = self
	var A := Life.new(); add_child(A); seed(5)
	var D := preload("res://scripts/level/docks/depot.gd")
	island("pier_d", rect(70, 30, 28, 40), 0.0, Color(0.9, 0.92, 0.95)); island("depot", rect(98, 30, 28, 32), 0.0, Color(0.86, 0.85, 0.82))
	D._wall_x(self, 84.3, 14, 46, 9.0, [[37, 42], [18, 23]], M.surface("paint", Color(0.83, 0.79, 0.7), 0.35, 0.55, 0.35, true))
	D.shutter(self, A, "bay1", Vector3(84.3, 0, 39.5), 5.0, 5.2, false); D.shutter(self, A, "bay2", Vector3(84.3, 4.8, 20.5), 5.0, 5.2, false)
	D.bay_frames(self, A, [[84.3, 39.5, 5.0], [84.3, 20.5, 5.0]])
	D.jib_crane(self, A, Vector3(59.6, 0, 13.2), 4.5, 12.0, PI * 0.15, 0.55, 26.0, 4)
	DocksDressing.place(self, "dock_crane", Vector3(64, 0, 42), PI * 0.75, 13.0, true, 0.35)
	var G := preload("res://scripts/level/g655/g655.gd"); G.legs(self, Vector3(64, 0, 42), PI * 0.75)
	G.edges(self, rect(70, 30, 28, 40), 0.0, [["n", 56, 84], ["s", 56, 84], ["w", 10, 50], ["e", 10, 14], ["e", 46, 50]], mat_dark)
	var cam := Camera3D.new(); cam.fov = 55; add_child(cam); cam.current = true; cam.near = 0.03
	var out := Image.create(W * 3, H * 4, false, Image.FORMAT_RGB8); var n := 0
	for v in [[Vector3(84, 1.2, 37), Vector3(-1, 0.25, 0.5), 3.0], [Vector3(84, 5.2, 37.4), Vector3(-1, -0.4, 0.8), 3.0], [Vector3(84.3, 2.6, 39.5), Vector3(-1, 0, 0.15), 8.0],
			[Vector3(84.3, 0.6, 18.4), Vector3(-0.8, 0.4, 1.4), 2.4], [Vector3(84.3, 0, 20.5), Vector3(-1, 0.5, 0.4), 3.0], [Vector3(70, -0.4, 50), Vector3(0.6, 0.1, 1), 3.5],
			[Vector3(64, 1.0, 42), Vector3(-0.6, 0.15, -1), 5.0], [Vector3(64, 7.5, 42), Vector3(-0.6, -0.2, -1), 8.0], [Vector3(64, 6, 42), Vector3(-1, 0.05, -0.5), 17.0],
			[Vector3(59.6, 8, 13.2), Vector3(0.5, -0.3, 1), 6.0], [Vector3(59.6, 12, 13.2), Vector3(-0.5, -0.2, 1), 9.0], [Vector3(59.6, 8, 13.2), Vector3(0.5, 0.05, 1), 20.0]]:
		cam.global_position = v[0] + (v[1] as Vector3).normalized() * v[2]; cam.look_at(v[0]); cam.reset_physics_interpolation()
		RenderingServer.render_loop_enabled = false
		for k in 3: await get_tree().process_frame
		RenderingServer.render_loop_enabled = true; await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image(); im.convert(Image.FORMAT_RGB8); im.resize(W, H)
		out.blit_rect(im, Rect2i(0, 0, W, H), Vector2i(n % 3 * W, n / 3 * H)); n += 1; print("[g655] view ", n)
	out.save_png(file); print("[g655] saved ", file); get_tree().quit()
