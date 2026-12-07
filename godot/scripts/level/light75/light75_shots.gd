extends Node
## light75 still tour (--light75-shots=<prefix>[,only=a,b]): free camera at absolute final coordinates; saves <prefix>_<name>.png, quits.
## [name, camera position, look-at point, fov]
const SPOTS := [
	["plaza", Vector3(0, 14, 56), Vector3(0, 1.0, 28), 62.0],
	["plaza_east", Vector3(-10, 2.6, 20), Vector3(14, 2.0, 36), 64.0],
	["market", Vector3(-70, 3.0, 52), Vector3(-90, 1.5, 32), 66.0],
	["tiers", Vector3(-70, 7.0, 14), Vector3(-84, 4.8, 2), 66.0],
	["gardens", Vector3(-48, 11.5, 2), Vector3(-72, 9.0, -28), 66.0],
	["junkyard", Vector3(0, 3.5, 100), Vector3(0, 2.0, 140), 66.0],
	["docks", Vector3(60, 2.6, 42), Vector3(76, 1.0, 24), 66.0],
	["arena", Vector3(0, 4.0, -118), Vector3(0, 3.0, -150), 66.0],
	["lamp1", Vector3(-17, 4.5, 40), Vector3(-17, 2.0, 30), 70.0],
	["lamp2", Vector3(18, 4.5, 12), Vector3(18, 1.5, 22), 70.0],
	["lamp3", Vector3(-78, 6, 36), Vector3(-78, 3.0, 26), 70.0],
	["lamp4", Vector3(-82, 8.5, 12), Vector3(-82, 5.5, 2), 70.0],
	["lamp5", Vector3(-54, 13, -10), Vector3(-54, 10, -20), 70.0],
	["lamp6", Vector3(0, 6, -122), Vector3(0, 3.5, -140), 70.0],
]
var prefix := ""
var only := []
var _i := -1
var _f := 0
var _cam: Camera3D

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--light75-shots="):
			var parts := a.substr(16).split(",only=")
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
		print("[light75-shots] ", SPOTS[_i][0])
