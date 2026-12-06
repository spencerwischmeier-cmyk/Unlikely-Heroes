extends Node
## Free-camera still tour of Container Row and the Crane Bot arena (--look52-shots=<prefix>[,only=a,b]).
## Spots are offsets from the Row's / arena's centre so they follow the layout spread. Saves <prefix>_<name>.png, quits.
## [name, origin ("row"|"arena"), camera offset, look-at offset, fov]
const SPOTS := [
	["row_entry", "row", Vector3(26, 3.0, 8), Vector3(-14, 1.5, -4), 65.0],
	["row_high", "row", Vector3(26, 12, 17), Vector3(-6, 0, -4), 62.0],
	["row_wall", "row", Vector3(8, 2.2, 14), Vector3(-12, 3.0, -6), 62.0],
	["row_smelter", "row", Vector3(0, 3.0, 8), Vector3(-6, 1.5, -17), 62.0],
	["arena_wide", "arena", Vector3(-19, 3.0, 12), Vector3(3, 3.5, -22), 66.0],
	["arena_boss", "arena", Vector3(-8, 2.4, 11), Vector3(1, 4.0, -26), 60.0],
	["arena_gate", "arena", Vector3(16, 4.0, 4), Vector3(-24, 3, 0), 66.0],
	["arena_high", "arena", Vector3(0, 18, 20), Vector3(0, 0, -10), 62.0],
]
var prefix := ""
var only := []
var _i := -1
var _f := 0
var _cam: Camera3D

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--look52-shots="):
			var parts := a.substr(15).split(",only=")
			prefix = parts[0]
			if parts.size() > 1: only = Array(parts[1].split(","))
			if only.is_empty() and a.contains(",only"): pass

func _origin(which: String) -> Vector3:
	var L = get_parent()
	if which == "row":
		var r: Rect2 = L.islands.get("yard_row", Rect2(-58, -100, 28, 38))
		return Vector3(r.get_center().x, 0, r.get_center().y)
	var br: Node3D = L.find_child("ArenaBridge", true, false)
	return Vector3(br.global_position.x, 0, br.global_position.z) if br else Vector3.ZERO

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
		var o := _origin(s[1])
		game.player.global_position = o + Vector3(0, 60, 0)   # out of the way, but still streaming the area
		if _cam == null:
			_cam = Camera3D.new(); get_parent().add_child(_cam)
		_cam.fov = s[4]; _cam.current = true
		_cam.global_position = o + s[2]
		_cam.look_at(o + s[3])
		return
	if _f == 30:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, SPOTS[_i][0]])
		print("[look52-shots] ", SPOTS[_i][0])
