extends Node
## f884 logger (dev only, `--f884-log=<file.tsv>`, beside any driver): where Dodger is, 20 times a game second, for tools/an.py, which
## tests the way he flew against every drawn triangle. Columns: t, seen (drawn), Dodger x y z, Vesk's head x y z, lens x y z, fight share,
## inside a solid (its path), controls locked, on the 16:9 picture. `--f884-launch`: he flies with Vesk from the start.
var f: FileAccess
var t := 0.0
var n := 0
var _q := PhysicsShapeQueryParameters3D.new()

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS; process_priority = 1003
	for a in OS.get_cmdline_user_args(): if a.begins_with("--f884-log="): f = FileAccess.open(a.substr(11), FileAccess.READ_WRITE if FileAccess.file_exists(a.substr(11)) else FileAccess.WRITE)
	f.seek_end()
	var s := SphereShape3D.new(); s.radius = 0.2
	_q.shape = s; _q.collision_mask = 1

func _process(dt: float) -> void:
	if get_tree().paused: return
	t += dt; n += 1
	if n % 3 != 0 or Game.main == null or Game.player == null: return
	var dg: Node = Game.main.get_node_or_null("Dodger")
	var cam := get_viewport().get_camera_3d()
	if dg == null or cam == null or dg.get("drone") == null: return
	if OS.get_cmdline_user_args().has("--f884-launch") and dg.state != "follow":
		if not Game.is_complete("dodger_launch"): Game.complete("dodger_launch")
		dg.state = "follow"; dg.drone.visible = true
	if dg.state != "follow": return
	var d: Vector3 = dg.drone.global_position
	var v: Vector3 = Game.player.global_position + Vector3(0, 1.55, 0)
	var c := cam.global_position
	_q.transform = Transform3D(Basis(), d); _q.exclude = [Game.player.get_rid()]
	var h := cam.get_world_3d().direct_space_state.intersect_shape(_q, 1)
	var l := cam.global_transform.affine_inverse() * d
	var k := tan(deg_to_rad(cam.fov) * 0.5)
	var on := l.z < -0.1 and absf(l.y) < -l.z * k and absf(l.x) < -l.z * k * 16.0 / 9.0
	f.store_line("%.2f\t%d\t%.3f\t%.3f\t%.3f\t%.3f\t%.3f\t%.3f\t%.3f\t%.3f\t%.3f\t%.2f\t%s\t%d\t%d" % [t, int(dg.drone.is_visible_in_tree()), d.x, d.y, d.z, v.x, v.y, v.z, c.x, c.y, c.z,
		float(dg.life.fight_k) if dg.get("life") else 0.0, "" if h.is_empty() else String((h[0].collider as Node).get_path()).trim_prefix("/root/Main/Level/"), int(Game.input_locked), int(on)])
	if n % 60 == 0: f.flush()
