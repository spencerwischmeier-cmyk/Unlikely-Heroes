extends Node
## tex224 close-up stills (--tex224-shots=<prefix>): low grazing cameras on plaza floor/wall and the story30 notices; saves <prefix>_<name>.png, quits.
const SPOTS := [
	["floor_graze", Vector3(0, 0.9, 50), Vector3(0, 0.0, 22), 60.0],
	["notice_site", Vector3(26.5, 1.7, 41.0), Vector3(20.6, 1.5, 35.4), 45.0],
	["notice_chairs", Vector3(-28.0, 1.7, 41.5), Vector3(-33.0, 1.5, 36.55), 45.0],
	["notice_shift", Vector3(-49.0, 1.7, 34.0), Vector3(-54.0, 1.5, 29.45), 45.0],
	["wall_graze", Vector3(14, 1.6, 22), Vector3(-17, 2.0, 32), 40.0],
]
var prefix := ""
var _i := -1
var _f := 0
var _cam: Camera3D

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--tex224-shots="): prefix = a.substr(15)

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
		if _i >= SPOTS.size(): get_tree().quit(); return
		var s: Array = SPOTS[_i]
		game.player.global_position = s[1]; game.player.velocity = Vector3.ZERO
		if _cam == null:
			_cam = Camera3D.new(); get_parent().add_child(_cam)
		_cam.fov = s[3]; _cam.current = true
		_cam.global_position = s[1]; _cam.look_at(s[2])
		return
	if _f == 50:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, SPOTS[_i][0]])
		print("[tex224-shots] ", SPOTS[_i][0], " texmem MB ", snappedf(Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, 0.01))
