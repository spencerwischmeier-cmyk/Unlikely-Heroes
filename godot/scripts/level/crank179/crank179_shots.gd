extends Node
## crank179 dev stills (`--crank179-shots=<prefix>`, optional `--crank179-spots=junk,plaza,dish`): spawns a test crank switch
## at each spot (the same switch_target.gd every story crank uses), shoots it idle, mid-turn and done, then quits.
## Use with and without `--no-crank179` for before/after.
const Spread := preload("res://scripts/level/layout/spread.gd")
const SPOTS := { "junk": Vector3(-6, 0.1, 82), "plaza": Vector3(0, 0.1, 40), "dish": Vector3(16.5, 20.1, -36), "terrace": Vector3(-36, 0.1, 37) }
var prefix := ""
var spots: Array = ["junk", "plaza", "dish"]
var _i := -1
var _f := 0
var _t := 0.0
var _phase := 0
var _sw: Node3D
var _cam: Camera3D

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--crank179-shots="): prefix = a.substr(17)
		elif a.begins_with("--crank179-spots="): spots = a.substr(17).split(",")

func _floor_y(x: float, y: float, z: float) -> float:
	var sp: PhysicsDirectSpaceState3D = (get_parent() as Node3D).get_world_3d().direct_space_state
	var h := sp.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(x, y + 3.0, z), Vector3(x, y - 6.0, z)))
	return h.position.y if not h.is_empty() else y

func _shot(tag: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s_%s_%s.png" % [prefix, spots[_i], tag])
	print("[crank179-shots] ", spots[_i], " ", tag)

func _process(dt: float) -> void:
	if prefix == "": return
	var game := get_tree().root.get_node_or_null("Game")
	if game == null or game.get("player") == null: return
	_f += 1
	if _i < 0 and _f < 100: return
	if _f % 10 == 0:
		for n in get_tree().root.find_children("*", "CanvasLayer", true, false): n.visible = false
	if _phase == 0 and _f > 30:
		_i += 1; _f = 0
		if _i >= spots.size(): get_tree().quit(); return
		var p: Vector3 = Spread.at(SPOTS[spots[_i]]); p.y = _floor_y(p.x, p.y, p.z)
		game.player.global_position = p + Vector3(0, 0, 7); game.player.velocity = Vector3.ZERO
		if is_instance_valid(_sw): _sw.queue_free()
		_sw = preload("res://scripts/level/switch_target.gd").new(); _sw.label_text = "CRANK"
		get_parent().add_child(_sw); _sw.global_position = p
		if _cam == null:
			_cam = Camera3D.new(); get_parent().add_child(_cam)
		_cam.fov = 48.0; _cam.current = true
		_cam.global_position = p + Vector3(1.6, 1.6, 3.5)
		_cam.look_at(p + Vector3(0, 0.95, 0))
		_phase = 1; _t = 0.0
	elif _phase == 1 and _f == 25:
		_shot("idle"); _phase = 2
	elif _phase == 2 and _f == 30:
		_sw.damage(1.0, _sw.global_position, Vector3.ZERO); _t = 0.0; _phase = 3
	elif _phase == 3:
		_t += dt
		if _t > 0.30 and _phase == 3:
			_phase = 4; _shot("turn")
	elif _phase == 4:
		_t += dt
		if _t > 2.2:
			_phase = 5; _shot("done")
	elif _phase == 5:
		_phase = 0; _f = 0
