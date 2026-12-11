extends Node
## cam269 still maker (`--cam269-shots=<prefix>`, with `--enemy-test=boss --et-bot --no-title --no-cutscenes --save=<name>`, xvfb, gl_compatibility,
## `--resolution 1280x720`; add `--no-cam269` for the "before" pair). Dev only. Once the Crane Bot fight is running it stages the two things the beta
## found, the way the fight puts them: (1) the boss's magnet (with its hit flash at full) swung to 2 m in front of the lens and, a moment later, the
## lens inside it; (2) a dust puff kicked up 0.5 m in front of the lens. Saves <prefix>_magnet.png, <prefix>_inside.png, <prefix>_dust.png, then quits.
var prefix := ""
var _f := 0
var _boss: Node3D

func _ready() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--cam269-shots="): prefix = a.substr(15)
	process_priority = 100     # before cam269 (136): the director sees the staged magnet, as it would a real swing

func _process(_dt: float) -> void:
	var pl = Game.player; var gc = Game.cam
	if pl == null or gc == null or Game.level == null or not gc.camera.current: return
	if _boss == null or not is_instance_valid(_boss):
		for n in get_tree().get_nodes_in_group("boss"):
			if n is Node3D and n.has_method("center") and not bool(n.get("dead")) and not (str(n.get("state")) in ["off", "intro"]): _boss = n; break
		if _boss == null: return
		_f = 0
	_f += 1
	var cam: Camera3D = gc.camera
	var lens: Vector3 = cam.get_global_transform_interpolated().origin
	var fwd: Vector3 = -cam.global_basis.z
	var mg: Node3D = _boss.get("magnet")
	mg.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # (the boss poses it every physics tick; the stills put it where the lens is)
	if _f >= 20 and _f < 60:
		mg.global_position = lens + fwd * 2.0 + Vector3(0, -0.2, 0)
		_boss.set("flash", 1.0)
		if _f == 55: _save("magnet")
	elif _f >= 60 and _f < 100:
		mg.global_position = lens + Vector3(0, 0.1, 0)
		_boss.set("flash", 1.0)
		if _f == 95: _save("inside")
	elif _f == 110:
		FX.dust(lens + fwd * 0.5, 16, 1.6)
		FX.dust(lens + fwd * 0.8 + Vector3(0.2, 0, 0), 16, 1.6)
		FX.dust(lens + fwd * 0.35 + Vector3(-0.1, -0.1, 0), 16, 1.6)
	elif _f == 114: _save("dust")
	elif _f > 118: get_tree().quit()

func _save(tag: String) -> void:
	var img := get_viewport().get_texture().get_image()
	if img != null: img.save_png("%s_%s.png" % [prefix, tag])
