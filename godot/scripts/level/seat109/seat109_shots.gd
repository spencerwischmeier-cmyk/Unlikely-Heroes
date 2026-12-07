extends Node
## seat109 still tour (--seat109-shots=<prefix>): close free-camera views of the props the audit fixed; saves <prefix>_<name>.png, quits.
const SPOTS := [
	["pier_a_brackets", Vector3(69, 1.3, 40.6), Vector3(69, 0.3, 43.4), 60.0],
	["pier_b_brackets", Vector3(92.6, 5.3, -9.5), Vector3(95.4, 4.2, -9.5), 60.0],
	["cafe_roof_crate", Vector3(-17.4, 9.0, 24.5), Vector3(-20.6, 7.9, 21.4), 60.0],
]
var prefix := ""
var _i := -1
var _f := 0
var _cam: Camera3D

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seat109-shots="): prefix = a.substr(16)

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
		print("[seat109-shots] ", SPOTS[_i][0])
