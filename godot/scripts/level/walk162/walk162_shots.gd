extends Node
## walk162 still tour (`--walk162-shots=<prefix>`): free-camera views of the off-world boarding sign and the Scrapline viaduct; saves <prefix>_<name>.png, quits.
const SPOTS := [
	["sign_close", Vector3(71.4, 3.0, 40.6), Vector3(71.4, 3.45, 43.6), 55.0],
	["sign_wide", Vector3(73.8, 2.6, 37.5), Vector3(71.0, 3.2, 43.6), 60.0],
	["viaduct", Vector3(-1.5, 2.4, 47.5), Vector3(-1.0, 0.6, 58.0), 70.0],
]
var prefix := ""
var _i := -1
var _f := 0
var _cam: Camera3D

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--walk162-shots="): prefix = a.substr(16)

func _process(_dt: float) -> void:
	if prefix == "": return
	var game := get_tree().root.get_node_or_null("Game")
	if game == null or game.get("player") == null: return
	_f += 1
	if _i < 0 and _f < 100: return
	if _f % 10 == 0:
		for n in get_tree().root.find_children("*", "CanvasLayer", true, false): n.visible = false
	if _i < 0 or _f > 40:
		_i += 1; _f = 0
		if _i >= SPOTS.size(): get_tree().quit(); return
		var s: Array = SPOTS[_i]
		game.player.global_position = s[1] + Vector3(0, -30, 0); game.player.velocity = Vector3.ZERO
		if _cam == null:
			_cam = Camera3D.new(); get_parent().add_child(_cam)
		_cam.fov = s[3]; _cam.current = true
		_cam.global_position = s[1]; _cam.look_at(s[2])
		return
	if _f == 30:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, SPOTS[_i][0]])
		print("[walk162-shots] ", SPOTS[_i][0])
