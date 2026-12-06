extends Node
## look64 still tour (--look64-shots=<prefix>[,only=a,b]): free camera, absolute final coordinates; saves <prefix>_<name>.png, quits.
## [name, camera position, look-at point, fov]
const SPOTS := [
	["plaza_fountain", Vector3(-17, 2.6, 43), Vector3(2, 1.0, 26), 66.0],
	["plaza_north", Vector3(2, 3.0, 43), Vector3(-2, 2.0, 18), 64.0],
	["plaza_east", Vector3(-10, 2.6, 20), Vector3(14, 2.0, 36), 64.0],
	["plaza_west", Vector3(14, 2.6, 22), Vector3(-17, 2.0, 32), 64.0],
	["plaza_high", Vector3(0, 16, 50), Vector3(0, 0, 28), 62.0],
	["docks_a", Vector3(60, 2.6, 42), Vector3(76, 1.0, 24), 66.0],
	["docks_edge", Vector3(62, 2.5, 18), Vector3(78, 0.5, 40), 66.0],
	["docks_d", Vector3(88, 3.0, 13), Vector3(108, 1.0, 40), 66.0],
	["docks_depot", Vector3(114, 3.0, 47), Vector3(126, 1.5, 22), 66.0],
	["docks_berth", Vector3(144, 3.0, 20), Vector3(160, 1.0, 38), 66.0],
	["plaza_bank", Vector3(11, 2.2, 33), Vector3(19, 1.6, 42), 66.0],
	["plaza_lamp", Vector3(-12, 2.0, 31), Vector3(-19.9, 1.5, 37), 66.0],
	["docks_ring", Vector3(72, 1.8, 36), Vector3(72.7, 0.9, 43.9), 64.0],
	["docks_coil", Vector3(73, 1.8, 25), Vector3(79.7, 0.3, 32), 64.0],
	["docks_high", Vector3(88, 24, 56), Vector3(86, 0, 28), 62.0],
]
var prefix := ""
var only := []
var _i := -1
var _f := 0
var _cam: Camera3D

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--look64-shots="):
			var parts := a.substr(15).split(",only=")
			prefix = parts[0]
			if parts.size() > 1: only = Array(parts[1].split(","))

func _process(_dt: float) -> void:
	if prefix == "": return
	var game := get_tree().root.get_node_or_null("Game")
	if game == null or game.get("player") == null: return
	_f += 1
	if _i < 0 and _f < 100: return
	if _i < 0 or _f > 40:
		_i += 1; _f = 0
		while _i < SPOTS.size() and not only.is_empty() and not only.has(SPOTS[_i][0]): _i += 1
		if _i >= SPOTS.size(): get_tree().quit(); return
		var s: Array = SPOTS[_i]
		game.player.global_position = s[1] + Vector3(0, 60, 0)
		if _cam == null:
			_cam = Camera3D.new(); get_parent().add_child(_cam)
		_cam.fov = s[3]; _cam.current = true
		_cam.global_position = s[1]
		_cam.look_at(s[2])
		return
	if _f == 30:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, SPOTS[_i][0]])
		print("[look64-shots] ", SPOTS[_i][0])
