extends "res://scripts/level_skyharbor.gd"
## pick505 bench (dev, pick505_bench.tscn): the real builders of everything Vesk collects, plus a gate and a floor button, held
## still in the level's light. On lavapipe Forward+: ... -- --quality=pc --pick505-out=<prefix> [--no-pick505]
class Life extends Node3D:
	var sprockets := []; var buttons := []; var blinkers := []; var belts := []
func _physics_process(_dt: float) -> void: pass
func _ready() -> void:
	var Mn = load("res://scripts/main.gd").new()
	Mn._build_environment()
	for c in Mn.get_children(): Mn.remove_child(c); add_child(c)
	(Mn.env as Environment).sdfgi_enabled = false; (Mn.env as Environment).volumetric_fog_enabled = false
	Mn.free()
	Game.level = self
	box(Vector3(0, -0.1, 0), Vector3(40, 0.2, 30), M.std(Color(0.5, 0.45, 0.4)), false)
	var A := Life.new(); add_child(A)
	var D := preload("res://scripts/level/docks/depot.gd")
	D.sprocket(A, Vector3(-1.5, 1, 0))
	var G = load("res://scripts/level/gardens/garden_life.gd").new(); G.set_process(false); add_child(G); G.set_process(false); G.add_sprocket(Vector3(-0.5, 1, 0))
	var B = load("res://scripts/level/mast/mast_build.gd"); B.sprocket(self, A, "bench505", Vector3(0.5, 0.25, 0))
	var C = load("res://scripts/systems/collectibles.gd").new(); add_child(C); C.set_process(false)
	C._spawn("washer", "b", Vector3(1.6, 1, 0)); C._spawn("page", "b", Vector3(2.7, 1, 0))
	var K = load("res://scripts/combat.gd").new(); add_child(K); K.set_process(false); K.set_physics_process(false)
	seed(5)
	K.drop_nuts(Vector3(0, 0.4, 3), 1); K.drop_cell(Vector3(0.6, 0.4, 3))
	for id in K.ORDER: Game.data.unlocked[id] = true
	K._load_weapons()
	for id in K.wdata: K.wdata[id].ammo = 0
	K.drop_ammo(Vector3(1.3, 0.4, 3))
	for p in K.pickups: p.node.rotation = Vector3(0.35, 0.5, 0.0)
	gate("bench", Vector3(12, 0, 0), 3.0)
	D.button(self, A, Vector3(-10, 0, 0), "", func(): pass)
	var cam := Camera3D.new(); cam.fov = 40; add_child(cam); cam.current = true
	get_viewport().disable_3d = true
	for k in 30: await get_tree().process_frame
	print("[pick505] built, drops ", K.pickups.size())
	var n := 0
	for v in [[Vector3(-0.2, 1.4, 2.6), Vector3(-0.35, 0.95, 0)], [Vector3(2.3, 1.2, 2.3), Vector3(2.15, 1.0, 0)], [Vector3(0.65, 0.95, 5.0), Vector3(0.65, 0.42, 3)], [Vector3(14.0, 2.4, 6.5), Vector3(12, 2.0, 0)], [Vector3(-9.0, 1.4, 2.4), Vector3(-10, 0.1, 0)]]:
		cam.global_position = v[0]; cam.look_at(v[1])
		get_viewport().disable_3d = false
		for k in 6: await get_tree().process_frame
		await RenderingServer.frame_post_draw
		for a in OS.get_cmdline_user_args():
			if a.begins_with("--pick505-out="): get_viewport().get_texture().get_image().save_png("%s_%d.png" % [a.substr(14), n])
		n += 1
	get_tree().quit()
