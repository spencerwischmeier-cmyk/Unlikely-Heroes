extends Node
## --look47-shots=<prefix> [--look47-only=a,b]: visits the look47 spots, saves <prefix>_<spot>.png, quits.
## Each spot: [name, player position, look-at point, free camera position].
const SPOTS := [
	["mast_wide", Vector3(28, 8.1, -41), Vector3(24, 12, -44), Vector3(52, 22, -14)],
	["mast_catwalk", Vector3(28, 8.1, -41), Vector3(27, 11, -30), Vector3(34, 9, -20)],
	["mast_pylon", Vector3(34, 3.1, -46), Vector3(44, 19, -52), Vector3(30, 8, -40)],
	["mast_gallery", Vector3(14, 8.1, -44), Vector3(20, 25, -40), Vector3(6, 10, -22)],
	["mast_below", Vector3(28, 8.1, -41), Vector3(26, 10, -46), Vector3(26, -2, -22)],
	["turbine_b", Vector3(90, 4.1, -2), Vector3(93, 7, -3), Vector3(86, 6, 6)],
	["turbine_a", Vector3(70, 0.1, 36), Vector3(76, 7, 39), Vector3(68, 4, 30)],
	["turbine_c", Vector3(100, 6.1, -38), Vector3(103, 8, -43), Vector3(96, 9, -34)],
	["piers_under", Vector3(90, 4.1, -2), Vector3(96, -6, -22), Vector3(120, 2, 6)],
	["piers_wide", Vector3(90, 4.1, -2), Vector3(96, 2, -26), Vector3(124, 16, 12)],
	["dish_rail", Vector3(20, 20.1, -48.5), Vector3(8, 8, -86), Vector3(13, 25, -57)],
	["viaduct", Vector3(1.5, 0.1, 91), Vector3(0, 3, 60), Vector3(8, 6, 99)],
	["cableway", Vector3(-27, 6.7, -40), Vector3(4, 8, -53), Vector3(-34, 11, -34)],
]
var prefix := ""
var only := []
var _i := -1
var _f := 0
var _cam: Camera3D

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--look47-only="): only = Array(a.substr(14).split(","))

func _process(_dt: float) -> void:
	var game := get_tree().root.get_node_or_null("Game")
	if game == null or game.get("player") == null: return
	var p = game.player
	_f += 1
	if _i < 0 and _f < 30: return
	if _i < 0 or _f > 36:
		_i += 1; _f = 0
		while _i < SPOTS.size() and not only.is_empty() and not only.has(SPOTS[_i][0]): _i += 1
		if _i >= SPOTS.size(): get_tree().quit(); return
		var s: Array = SPOTS[_i]
		p.global_position = s[1]; p.velocity = Vector3.ZERO
		if _cam == null:
			_cam = Camera3D.new(); _cam.fov = 60; get_parent().add_child(_cam)
		_cam.current = true; _cam.global_position = s[3]; _cam.look_at(s[2])
		return
	if _f == 30:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, SPOTS[_i][0]])
		print("[look47-shots] ", SPOTS[_i][0])
