extends Node
## crank_small dev stills (`--crank-small-shots=<prefix>`): finds Lucky Clank and the Tootle Cart, shoots each idle and
## mid-crank after a hit, then quits. Use with and without `--no-crank-small` for before/after. (The hit pays out like
## a real one: dev only.)
var prefix := ""
var _props: Array = []
var _names: Array = []
var _i := -1
var _f := 0
var _phase := 0
var _t := 0.0
var _cam: Camera3D

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--crank-small-shots="): prefix = a.substr(20)

func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s_%s.png" % [prefix, _names[_i], tag])
	print("[crank-small-shots] ", _names[_i], " ", tag)

func _process(dt: float) -> void:
	if prefix == "": return
	var game := get_tree().root.get_node_or_null("Game")
	if game == null or game.get("player") == null: return
	_f += 1
	if _i < 0:
		if _f < 100: return
		for n in get_tree().root.find_children("*", "StaticBody3D", true, false):
			if "crank_pivot" in n and "globe" in n: _props.append(n); _names.append("clank")
			elif "hat" in n and "spin" in n and "crank" in n: _props.append(n); _names.append("busker")
		print("[crank-small-shots] found ", _names)
	if _f % 10 == 0:
		for n in get_tree().root.find_children("*", "CanvasLayer", true, false): n.visible = false
	if _phase == 0 and _f > 30:
		_i += 1; _f = 0
		if _i >= _props.size(): get_tree().quit(); return
		var p: Node3D = _props[_i]
		var b := p.global_transform.basis
		game.player.global_position = p.global_position + b.z * 6.0 + b.x * -3.0; game.player.velocity = Vector3.ZERO
		if _cam == null:
			_cam = Camera3D.new(); get_parent().add_child(_cam)
		_cam.fov = 40.0; _cam.current = true
		if _names[_i] == "clank":
			_cam.global_position = p.global_position + b * Vector3(0.9, 1.0, 1.9)
			_cam.look_at(p.global_position + b * Vector3(0.12, 0.65, 0.3))
		else:
			_cam.global_position = p.global_position + b * Vector3(2.2, 1.35, 1.3)
			_cam.look_at(p.global_position + b * Vector3(0.45, 0.9, 0.1))
		_phase = 1
	elif _phase == 1 and _f == 25:
		_shot("idle"); _phase = 2
	elif _phase == 2 and _f == 30:
		var p: Node = _props[_i]
		p.damage(1.0, p.global_position + Vector3(0, 0.9, 0), Vector3.ZERO); _t = 0.0; _phase = 3
	elif _phase == 3:
		_t += dt
		if _t > 0.15: _phase = 4; _shot("hit")
	elif _phase == 4:
		_t += dt
		if _t > 2.0: _phase = 0; _f = 0
