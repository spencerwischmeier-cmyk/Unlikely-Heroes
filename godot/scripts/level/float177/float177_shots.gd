extends Node
## float177 dev stills: `--float177-shots=<prefix> --float177-cams=name@cx,cy,cz>lx,ly,lz|name2@...` (FINAL world coordinates).
## The player is parked at the look-at point, the HUD hidden, one still per cam saved as <prefix>_<name>.png, then quits.
var L: Node3D
var prefix := ""
var cams: Array = []
var _i := -1
var _f := 0
var _cam: Camera3D

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--float177-shots="): prefix = a.substr(17)
		elif a.begins_with("--float177-cams="):
			for c in a.substr(16).split("|"):
				var nm := c.get_slice("@", 0); var rest := c.get_slice("@", 1)
				var fr := rest.get_slice(">", 0).split_floats(","); var to := rest.get_slice(">", 1).split_floats(",")
				cams.append([nm, Vector3(fr[0], fr[1], fr[2]), Vector3(to[0], to[1], to[2])])

func _process(_dt: float) -> void:
	if prefix == "" or cams.is_empty(): return
	var game := get_tree().root.get_node_or_null("Game")
	if game == null or game.get("player") == null: return
	_f += 1
	if _i < 0 and _f < 160: return
	if _f % 10 == 0:
		for n in get_tree().root.find_children("*", "CanvasLayer", true, false): n.visible = false
	if _f > 40:
		_i += 1; _f = 0
		if _i >= cams.size(): get_tree().quit(); return
		var c: Array = cams[_i]
		game.player.global_position = Vector3(c[2].x, c[2].y + 0.5, c[2].z); game.player.velocity = Vector3.ZERO
		if _cam == null:
			_cam = Camera3D.new(); get_parent().add_child(_cam)
		_cam.fov = 65.0; _cam.current = true
		_cam.global_position = c[1]
		_cam.look_at(c[2])
		return
	if _f == 30 and _i >= 0:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, cams[_i][0]])
		print("[float177-shots] ", cams[_i][0])
