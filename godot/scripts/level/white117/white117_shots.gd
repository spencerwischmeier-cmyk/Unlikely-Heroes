extends Node
## white117 still tour (--white117-shots=<prefix>[,only=a,b]) with a free camera, HUD hidden: saves <prefix>_<name>.png,
## and prints every untextured pure-white surface in view range of each spot (render mode only: headless has no textures).
var prefix := ""
var only: Array = []
var cam: Camera3D
const SPOTS := [
	# name, player pos, camera pos, look-at, fov
	["arena_wide", Vector3(28, 0.2, -90), Vector3(40, 3.5, -92), Vector3(28, 1.0, -94), 65.0],
	["halt_wide", Vector3(0, 0.2, 100), Vector3(8, 3.2, 112), Vector3(0, 1.0, 98), 65.0],
	["plaza", Vector3(0, 0.2, 30), Vector3(-10, 4.0, 42), Vector3(2, 1.0, 22), 65.0],
	["docks", Vector3(30, 0.2, 40), Vector3(40, 4.0, 52), Vector3(28, 1.0, 36), 65.0],
	["row", Vector3(-45, 0.2, -120), Vector3(-30, 4.0, -108), Vector3(-50, 1.0, -124), 65.0],
]
func _process(_dt: float) -> void:
	if prefix == "": return
	var game := get_tree().root.get_node_or_null("Game")
	if game == null or game.get("player") == null or Engine.get_physics_frames() < 200: return
	set_process(false)
	_run(game)
func _frames(n: int) -> void:
	for i in n:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
func _run(game: Node) -> void:
	var parts := prefix.split(",only=")
	var pre := parts[0]
	if parts.size() > 1: only = Array(parts[1].split(","))
	cam = Camera3D.new(); get_parent().add_child(cam)
	for l in get_tree().root.find_children("*", "CanvasLayer", true, false): l.visible = false
	var pl: Node3D = game.player
	pl.set_physics_process(false)
	for sp in SPOTS:
		if not only.is_empty() and not only.has(sp[0]): continue
		pl.global_position = sp[1]; pl.velocity = Vector3.ZERO
		await _frames(60)
		cam.fov = sp[4]; cam.current = true; cam.global_position = sp[2]; cam.look_at(sp[3])
		await _frames(6)
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [pre, sp[0]])
		print("[white117] shot ", sp[0])
		var sc := preload("res://scripts/level/white117/scan.gd").new()
		sc.report(get_parent(), sp[2], 40.0)
		sc.free()
	get_tree().quit()
