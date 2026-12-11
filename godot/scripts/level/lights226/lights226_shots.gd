extends Node
## Stills for lights226 (`--lights226-shots=<prefix>`, with --lights226-fast): for a worn lamp, the busiest window
## material and a worn sign, a free camera frames it and saves two frames: _a steady (the start value, as before
## this pass) and _b at the moment of life (the lamp's dip, the windows' low drift, the sign's stutter).
## Run under xvfb with the opengl3 driver (headless renders nothing).
var prefix := ""
var D: Node
var spots: Array = []   # [name, target, cam pos, apply(Callable b), restore]
var _cam: Camera3D
var _i := -1
var _f := 0
const WAIT := 24

func _ready() -> void:
	process_priority = 900
	for a in OS.get_cmdline_user_args(): if a.begins_with("--lights226-shots="): prefix = a.substr(18)

func _pick() -> void:
	var worn: Array = D.lamps.filter(func(e): return e.worn and is_instance_valid(e.l))
	worn.sort_custom(func(x, y): return int(x.bulb != null) > int(y.bulb != null))
	if not worn.is_empty():
		var e: Dictionary = worn[0]
		var p: Vector3 = (e.l as Node3D).global_position
		spots.append(["lamp", p, p + Vector3(4.5, 0.8, 4.5), func(on: bool):
			(e.l as Light3D).light_energy = float(e.base) * (0.55 if on else 1.0)
			if e.bulb: (e.bulb as StandardMaterial3D).emission_energy_multiplier = float(e.bulb_base) * (0.6 if on else 1.0)])
	var ms: Array = D.mats.duplicate()
	ms.sort_custom(func(x, y): return int(x.users) > int(y.users))
	if not ms.is_empty():
		var e: Dictionary = ms[0]
		var n: Node3D = e.node
		var c: Vector3 = (n as VisualInstance3D).global_transform * (n as VisualInstance3D).get_aabb().get_center() if n is VisualInstance3D else n.global_position
		spots.append(["windows", c, c + Vector3(14.0, 4.0, 14.0), func(on: bool):
			(e.m as StandardMaterial3D).emission_energy_multiplier = float(e.base) * (0.85 if on else 1.0)])
	if not D.signs.is_empty():
		var s: Dictionary = D.signs[0]
		var lb: Label3D = s.lb
		var p := lb.global_position
		spots.append(["sign", p, p + lb.global_basis.z.normalized() * 5.0 + Vector3(0, 0.5, 0), func(on: bool):
			lb.modulate = (s.base as Color).darkened(0.35) if on else s.base])

var _n := 0
var _picked := false
func _process(_dt: float) -> void:
	_n += 1
	if _n % 60 == 0: print("[l226-shot] frame %d" % _n)
	if D == null or not (D.on or _picked): return
	if not _picked:
		_picked = true
		_pick(); D.on = false   # hold everything still while shooting
		if spots.is_empty(): get_tree().quit(); return
	_f += 1
	if _i < 0 or _f > WAIT + 18:
		if _i >= 0: (spots[_i][3] as Callable).call(false)
		_i += 1; _f = 0
		if _i >= spots.size(): get_tree().quit(); return
		var s: Array = spots[_i]
		Game.player.global_position = (s[2] as Vector3) + Vector3(0, -1.5, 0); Game.player.velocity = Vector3.ZERO
		if _cam == null: _cam = Camera3D.new(); _cam.fov = 50.0; get_tree().root.add_child(_cam)
		_cam.global_position = s[2]; _cam.look_at(s[1], Vector3.UP); _cam.make_current()
		print("[l226-shot] %s at %s" % [s[0], (s[1] as Vector3).snapped(Vector3.ONE * 0.1)])
		return
	if _cam: _cam.make_current()
	if _f == WAIT - 4: (spots[_i][3] as Callable).call(false)
	if _f == WAIT + 4: (spots[_i][3] as Callable).call(true)
	if _f == WAIT or _f == WAIT + 8:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s_%s.png" % [prefix, spots[_i][0], "a" if _f == WAIT else "b"])
