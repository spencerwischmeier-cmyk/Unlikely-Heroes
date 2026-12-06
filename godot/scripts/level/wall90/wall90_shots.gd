extends Node
## wall90 still tour (--wall90-shots=<prefix>[,only=a,b]): free camera at Vesk's eye height a few metres above the
## floors he walks, HUD hidden; saves <prefix>_<name>.png then quits. Compare with and without --no-wall90.
## [name, player position (final coordinates, as the ground tour's route spots), facing yaw, look-down pitch]
const SPOTS := [
	["plaza_west", Vector3(-14, 0.1, 25), -PI / 2, -0.2], ["plaza_east", Vector3(10, 0.1, 32), PI / 2, -0.2],
	["market", Vector3(-48, 0.1, 31), -PI / 2, -0.2], ["junkyard", Vector3(2, 0.1, 84), PI * 0.9, -0.3],
	
]
var prefix := ""
var only := []
var _i := -1
var _f := 0
var _cam: Camera3D

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--wall90-shots="):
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
		var dir := Vector3(sin(s[2]), 0, cos(s[2]))
		game.player.global_position = s[1] + Vector3(0, 60, 0)
		if _cam == null:
			_cam = Camera3D.new(); get_parent().add_child(_cam)
			for l in get_tree().root.find_children("*", "CanvasLayer", true, false): l.visible = false
		_cam.fov = 60.0; _cam.current = true
		_cam.global_position = s[1] + Vector3(0, 1.7, 0)
		_cam.look_at(_cam.global_position + dir * 3.0 + Vector3(0, tan(s[3]) * 3.0, 0))
		return
	if _f == 30:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, SPOTS[_i][0]])
		print("[wall90-shots] ", SPOTS[_i][0])
