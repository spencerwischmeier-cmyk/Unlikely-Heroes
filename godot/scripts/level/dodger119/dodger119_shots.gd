extends Node
## Still tool for dodger119 (`--dodger119-shots=<prefix>`): Vesk stands near the Market stalls; stills are taken after he has
## idled (a look at the stall), after a long idle (the orbit), and just after a big drop landing (a glance at Vesk).
## `--dodger119-at=x,y,z` moves the spot. Needs --no-title --no-cutscenes --no-bots.
var prefix := ""
var D: Node
var spot := Vector3(-69.0, 3.0, 38.0)
var _t := 0.0
var _stage := 0
var _land := -1.0

func _ready() -> void:
	process_priority = 900
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dodger119-at="):
			var s := a.substr(15).split(",")
			spot = Vector3(float(s[0]), float(s[1]), float(s[2]))

func _snap(name_: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s.png" % [prefix, name_])

func _process(dt: float) -> void:
	var game := get_tree().root.get_node_or_null("Game")
	if game == null or game.get("player") == null: return
	var pl: Node3D = game.player
	var d: Node = game.main.get_node_or_null("Dodger") if game.main else null
	if d == null or d.state != "follow": return
	_t += dt
	var cam = game.get("cam")
	if _stage == 0:
		pl.global_position = spot; pl.velocity = Vector3.ZERO
		var yaw := atan2(-71.0 - spot.x, 41.9 - spot.z) + 0.9
		pl.face_yaw = yaw
		if cam: cam.yaw = yaw
		_stage = 1; _t = 0.0
		return
	if cam and _stage < 4: cam.yaw = pl.face_yaw
	if _stage == 1 and _t > 7.0:
		_stage = 2; _snap("look")
	elif _stage == 2 and _t > 16.0:
		_stage = 3; _snap("orbit")
	elif _stage == 3 and _t > 17.0:
		_stage = 4; pl.global_position = spot + Vector3(0, 9, 0); pl.velocity = Vector3.ZERO; _land = -1.0
	elif _stage == 4:
		if pl.get("grounded") == true and _t > 18.5:
			if _land < 0.0: _land = _t
			if _t > _land + 0.7:
				_stage = 5; await _snap("glance"); get_tree().quit()
