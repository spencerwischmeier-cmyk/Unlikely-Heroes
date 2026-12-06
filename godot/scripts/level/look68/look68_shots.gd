extends Node
## look68 still tour (--look68-shots=<prefix>[,only=a,b]): free camera, absolute final coordinates; saves <prefix>_<name>.png, quits.
## [name, camera position, look-at point, fov]
const SPOTS := [
	["porch", Vector3(-1.5, 2.4, 137.6), Vector3(0, 1.8, 118), 66.0],
	["lane", Vector3(2, 2.4, 134), Vector3(-2, 1.6, 112), 64.0],
	["ground", Vector3(3, 1.5, 130), Vector3(-3, 0, 120), 60.0],
	["mast", Vector3(-3, 2.2, 125), Vector3(-9.5, 4.5, 133), 66.0],
	["heap", Vector3(-20, 3.0, 128), Vector3(-36, 1.5, 106), 66.0],
	["hull", Vector3(20, 3.0, 128), Vector3(36, 1.5, 106), 66.0],
	["gate", Vector3(0, 2.6, 121), Vector3(0, 2.0, 100), 64.0],
	["halt", Vector3(0, 3.0, 111), Vector3(0, 1.5, 90), 64.0],
	["works", Vector3(-26, 3.0, 113), Vector3(-40, 1.5, 95), 66.0],
	["top", Vector3(-1, 12, 127), Vector3(-1, 0, 126.2), 50.0],
	["high", Vector3(0, 40, 175), Vector3(0, 0, 125), 62.0],
]
var prefix := ""
var only := []
var _i := -1
var _f := 0
var _cam: Camera3D

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--look68-shots="):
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
		print("[look68-shots] ", SPOTS[_i][0])
