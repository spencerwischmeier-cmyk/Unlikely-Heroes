extends Node
## fog100 still tour (--fog100-shots=<prefix>[,only=a,b]): free camera at absolute final coordinates; saves <prefix>_<name>.png, quits.
## [name, camera position, look-at point, fov]
const SPOTS := [
	["viaduct", Vector3(0, 6, 62), Vector3(-70, -4, 150), 70.0],
	["plaza_rim", Vector3(14, 3, 36), Vector3(110, -6, 80), 70.0],
	["terrace", Vector3(-70, 8, 14), Vector3(-170, -2, -30), 70.0],
	["gardens", Vector3(-60, 12, -20), Vector3(-150, 0, -120), 70.0],
	["islets", Vector3(-20, 6, 70), Vector3(-150, -5, 190), 70.0],
	["docks", Vector3(70, 4, 10), Vector3(180, -10, -40), 70.0],
]
var prefix := ""
var only := []
var _i := -1
var _f := 0
var _cam: Camera3D

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--fog100-shots="):
			var parts := a.substr(15).split(",only=")
			prefix = parts[0]
			if parts.size() > 1: only = Array(parts[1].split(","))

func _process(_dt: float) -> void:
	if prefix == "": return
	var game := get_tree().root.get_node_or_null("Game")
	if game == null or game.get("player") == null: return
	_f += 1
	if _i < 0 and _f < 100: return
	if _f % 10 == 0:   # clean frames: no HUD
		for n in get_tree().root.find_children("*", "CanvasLayer", true, false): n.visible = false
	if _i < 0 or _f > 70:
		_i += 1; _f = 0
		while _i < SPOTS.size() and not only.is_empty() and not only.has(SPOTS[_i][0]): _i += 1
		if _i >= SPOTS.size(): get_tree().quit(); return
		var s: Array = SPOTS[_i]
		game.player.global_position = s[1] + Vector3(0, 0, 0)   # the player stands at the camera so the area's grade is blended in
		game.player.velocity = Vector3.ZERO
		if _cam == null:
			_cam = Camera3D.new(); get_parent().add_child(_cam)
		_cam.fov = s[3]; _cam.current = true
		_cam.global_position = s[1]
		_cam.look_at(s[2])
		return
	if _f == 60:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, SPOTS[_i][0]])
		print("[fog100-shots] ", SPOTS[_i][0])
