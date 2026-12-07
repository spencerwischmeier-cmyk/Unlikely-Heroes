extends Node
## card94 still tour (--card94-shots=<prefix>[,only=a,b]): free camera, saves <prefix>_<name>.png, quits.
const SPOTS := [
	["fountain", Vector3(0.6, 2.3, 33.4), Vector3(0, 2.2, 30.0), 62.0],
	["fountain_wide", Vector3(5, 3.0, 38.0), Vector3(0, 3.0, 28), 62.0],
	["junk_dust", Vector3(-1, 2.6, 78), Vector3(0, 2.4, 86), 60.0],
	["flue_sparkle", Vector3(3.0, 7.2, -23.4), Vector3(3.0, 7.0, -24.9), 40.0],
]
var arg := ""
var prefix := ""
var only := []
var _i := -1
var _f := 0
var _cam: Camera3D

func _ready() -> void:
	var parts := arg.split(",only=")
	prefix = parts[0]
	if parts.size() > 1: only = Array(parts[1].split(","))

func _process(_dt: float) -> void:
	var game := get_tree().root.get_node_or_null("Game")
	if game == null or game.get("player") == null: return
	_f += 1
	if _i < 0 and _f < 100: return
	if _i < 0 or _f > 70:
		_i += 1; _f = 0
		while _i < SPOTS.size() and not only.is_empty() and not only.has(SPOTS[_i][0]): _i += 1
		if _i >= SPOTS.size(): get_tree().quit(); return
		var s: Array = SPOTS[_i]
		game.player.global_position = s[1] + Vector3(0, 60, 0)
		if _cam == null:
			_cam = Camera3D.new(); get_parent().add_child(_cam)
		_cam.fov = s[3]; _cam.current = true
		_cam.global_position = s[1]; _cam.look_at(s[2])
		return
	if _f == 60:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, SPOTS[_i][0]])
		print("[card94-shots] ", SPOTS[_i][0])
