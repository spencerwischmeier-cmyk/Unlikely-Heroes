extends "res://scripts/level_skyharbor.gd"
## dock545 bench (dev, dock545_bench.tscn): depot.gd's own conveyor, door, rack, fuel line, crane and drone, in the
## level's light. On lavapipe Forward+: ... -- --quality=pc --dock545-out=<prefix> [--no-dock545]
class Life extends Node3D:
	var sprockets := []; var buttons := []; var blinkers := []; var belts := []; var riders := []; var doors := []; var loopers := []; var cranes := []; var spinners := []
func _physics_process(_dt: float) -> void: pass
func _ready() -> void:
	var Mn = load("res://scripts/main.gd").new()
	Mn._build_environment()
	for c in Mn.get_children(): Mn.remove_child(c); add_child(c)
	(Mn.env as Environment).sdfgi_enabled = false; (Mn.env as Environment).volumetric_fog_enabled = false
	Mn.free()
	box(Vector3(0, -0.1, 0), Vector3(60, 0.2, 40), M.std(Color(0.35, 0.45, 0.4)))
	Game.level = self
	var A := Life.new(); add_child(A); seed(5)
	var D := preload("res://scripts/level/docks/depot.gd")
	D.belt(self, A, "x", Vector3(-3, 1.2, 0), Vector3(3, 1.2, 0), 3.0, 4.0)
	D.shutter(self, A, "b", Vector3(10, 0, 0), 5.0, 5.2, true)
	D._rack(self, Vector3(-10, 0, 0))
	D._fuel_line(self, [Vector3(-2, 0.5, 8), Vector3(3, 0.5, 8)])
	D.jib_crane(self, A, Vector3(20, 0, 0), 4.5, 12.0, 0.6, 0.5, 26.0, 1)
	D._drone(self, A, [Vector3(10, 2.8, 8), Vector3(11, 2.8, 8)], 1.0)
	var cam := Camera3D.new(); cam.fov = 35; add_child(cam); cam.current = true
	var i := 0
	for v in [[Vector3(4.6, 2.3, 3.4), Vector3(1.6, 1.0, 0.6)], [Vector3(3.4, 0.35, 2.6), Vector3(0.6, 1.0, 0)], [Vector3(11.5, 1.6, 3.6), Vector3(10.4, 1.2, 0)], [Vector3(-7.2, 2.2, 4.0), Vector3(-9.0, 1.5, 0)], [Vector3(1.6, 1.3, 10), Vector3(0.6, 0.4, 8)], [Vector3(24.5, 2.2, 6.0), Vector3(20.6, 2.4, 0)], [Vector3(12.0, 4.2, 10.4), Vector3(10, 2.8, 8)]]:
		cam.global_position = v[0]; cam.look_at(v[1])
		for k in 2: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--dock545-out="): get_viewport().get_texture().get_image().save_png("%s_%d.png" % [a.substr(14), i])
		i += 1
	get_tree().quit()
