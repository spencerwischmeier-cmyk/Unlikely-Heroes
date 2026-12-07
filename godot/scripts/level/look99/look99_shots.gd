extends Node
## look99 still tour (--look99-shots=<prefix>[,only=a,b]): player-height free camera in each main area; saves <prefix>_<name>.png, quits.
## [name, origin ("abs"|"row"|"arena"), camera, look-at, fov]; row/arena spots are offsets so they follow the layout spread.
const SPOTS := [
	["junkyard", "abs", Vector3(0, 2.2, 112), Vector3(0, 1.8, 90), 68.0],
	["junk_lane", "abs", Vector3(-3, 2.2, 134), Vector3(2, 1.8, 112), 68.0],
	["viaduct", "abs", Vector3(1.5, 2.0, 91), Vector3(0, 2.0, 60), 68.0],
	["plaza", "abs", Vector3(0, 2.2, 52), Vector3(0, 1.8, 28), 68.0],
	["plaza_west", "abs", Vector3(14, 2.2, 22), Vector3(-17, 2.0, 32), 66.0],
	["docks", "abs", Vector3(60, 2.2, 42), Vector3(76, 1.8, 24), 68.0],
	["docks_d", "abs", Vector3(88, 2.2, 13), Vector3(108, 1.8, 40), 68.0],
	["row_entry", "row", Vector3(26, 2.2, 8), Vector3(-14, 1.8, -4), 68.0],
	["row_mid", "row", Vector3(8, 2.2, 14), Vector3(-12, 2.0, -6), 66.0],
	["row_smelter", "row", Vector3(0, 2.2, 8), Vector3(-6, 1.8, -17), 66.0],
	["arena", "arena", Vector3(-19, 2.2, 12), Vector3(3, 2.5, -22), 68.0],
	["terrace", "abs", Vector3(-70, 3.0, 52), Vector3(-90, 1.5, 32), 68.0],
	["tiers", "abs", Vector3(-70, 7.0, 14), Vector3(-84, 4.8, 2), 66.0],
	["gardens", "abs", Vector3(-48, 11.5, 2), Vector3(-72, 9.0, -28), 66.0],
]
var prefix := ""
var only := []
var _i := -1
var _f := 0
var _cam: Camera3D

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--look99-shots="):
			var parts := a.substr(15).split(",only=")
			prefix = parts[0]
			if parts.size() > 1: only = Array(parts[1].split(","))

func _origin(which: String) -> Vector3:
	var L = get_parent()
	if which == "row":
		var r: Rect2 = L.islands.get("yard_row", Rect2(-58, -100, 28, 38))
		return Vector3(r.get_center().x, 0, r.get_center().y)
	if which == "arena":
		var br: Node3D = L.find_child("ArenaBridge", true, false)
		return Vector3(br.global_position.x, 0, br.global_position.z) if br else Vector3.ZERO
	return Vector3.ZERO

func _process(_dt: float) -> void:
	if prefix == "": return
	var game := get_tree().root.get_node_or_null("Game")
	if game == null or game.get("player") == null: return
	_f += 1
	if _i < 0 and _f < 100: return
	if _f % 10 == 0:
		for n in get_tree().root.find_children("*", "CanvasLayer", true, false): n.visible = false
	if _i < 0 or _f > 60:
		_i += 1; _f = 0
		while _i < SPOTS.size() and not only.is_empty() and not only.has(SPOTS[_i][0]): _i += 1
		if _i >= SPOTS.size(): get_tree().quit(); return
		var s: Array = SPOTS[_i]
		var o := _origin(s[1])
		game.player.global_position = o + s[2]; game.player.velocity = Vector3.ZERO
		if _cam == null:
			_cam = Camera3D.new(); get_parent().add_child(_cam)
		_cam.fov = s[4]; _cam.current = true
		_cam.global_position = o + s[2]
		_cam.look_at(o + s[3])
		return
	if _f == 50:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, SPOTS[_i][0]])
		print("[look99-shots] ", SPOTS[_i][0])
