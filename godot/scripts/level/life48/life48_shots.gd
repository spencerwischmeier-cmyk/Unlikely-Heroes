extends Node
## Screenshot helper for life48 (--life48-shots=<prefix>): puts Vesk near a spot, a free camera looks at it.
## `--life48-cam=name,_,_,_,tx,ty,tz,px,py,pz`: Vesk stands at p and the game camera looks at t (the first three numbers are unused).
## `--life48-wait=<frames>` waits longer before the shot (default 150).
var prefix := ""
var spots: Array = []
var _i := -1
var _f := 0
var _cam: Camera3D
var wait := 150

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--life48-wait="): wait = int(a.substr(14))
		if a.begins_with("--life48-cam="):
			var s := a.substr(13).split(",")
			var v := PackedFloat32Array()
			for k in range(1, s.size()): v.append(float(s[k]))
			spots.append([s[0], Vector3(v[0], v[1], v[2]), Vector3(v[3], v[4], v[5]), Vector3(v[6], v[7], v[8]) if v.size() >= 9 else Vector3(v[0], v[1], v[2])])
	process_priority = 900

func _process(_dt: float) -> void:
	var game := get_tree().root.get_node_or_null("Game")
	if game == null or game.get("player") == null or spots.is_empty(): return
	_f += 1
	if _i < 0 or _f > wait + 20:
		_i += 1; _f = 0
		if _i >= spots.size():
			get_tree().quit(); return
		var s: Array = spots[_i]
		game.player.global_position = s[3]; game.player.velocity = Vector3.ZERO
		var pos: Vector3 = s[3]; var tgt: Vector3 = s[2]
		var yaw := atan2(tgt.x - pos.x, tgt.z - pos.z)
		game.player.face_yaw = yaw
		var cam = game.get("cam")
		if cam: cam.yaw = yaw; cam.pitch = -0.1; cam.global_position = pos + Vector3(-sin(yaw) * 3.5, 2.4, -cos(yaw) * 3.5); cam.cam_y = pos.y
		set_meta("yaw", yaw)
		return
	var cam2 = game.get("cam")
	if cam2 and has_meta("yaw"): cam2.yaw = get_meta("yaw"); cam2.pitch = -0.1
	if _f == wait:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, spots[_i][0]])
