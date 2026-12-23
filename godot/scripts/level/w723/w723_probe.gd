extends Node
## w723 probe (dev, `--w723-probe`, headless, --fixed-fps 60): the plaza roof's east half (13..21, 18.5..26.5, floor 12.2). Vesk stands 0.4 to
## 2 m from its walls and corners, the view goes to 16 directions at three pitches, 0.7 s each.
## `--w723-play=<seconds>`: instead he runs, turns and jumps about up there at random (`--w723-part=i/n` picks the seed), and every spell of the
## lens within 0.6 m of his chest is printed. `--w723-area=x0,z0,x1,z1,x,y,z`: somewhere else, starting (and put back) at x,y,z.
## `--w723-still=<prefix>` (with a real renderer): his back to the wall, he jumps; four pictures of the jump without w723, then four with it.
## Prints each place where the lens ends nearer than 0.6 m to his chest, what holds it, and the counts.
var spots: Array = []
var i := -1
var t := 9.0
var wait := 14.0
var near := 0
var least := 9.0
var held := {}
var sum := 0.0
var _part := 0

func _ready() -> void:
	process_priority = 1500
	for p in [Vector2(20.5, 18.9), Vector2(20.1, 19.3), Vector2(19.4, 19.8), Vector2(20.4, 21.5), Vector2(20.4, 24.0), Vector2(17.0, 19.0), Vector2(14.0, 19.0), Vector2(19.9, 20.8)]:
		for y in 16: for pt in [-0.35, 0.0, 0.3]: spots.append([Vector3(p.x, 12.25, p.y), y * TAU / 16.0, pt])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--w723-yaw="): _yaw = float(a.get_slice("=", 1))
		if a.begins_with("--w723-still="): _still = a.get_slice("=", 1)
		if a.begins_with("--w723-area="):
			var q := a.get_slice("=", 1).split_floats(",")
			_area = Rect2(q[0], q[1], q[2] - q[0], q[3] - q[1]); _start = Vector3(q[4], q[5], q[6])
		if a.begins_with("--w723-play="): _play = true; _len = float(a.get_slice("=", 1))
		if a.begins_with("--w723-part="):      # `i/n`, i from 0: every n-th view
			var v := a.get_slice("=", 1).split("/"); _part = int(v[0]); var all := spots; spots = []
			for k in range(int(v[0]), all.size(), int(v[1])): spots.append(all[k])

func _process(dt: float) -> void:
	var pl = Game.player
	if pl == null or Game.cam == null: return
	wait -= dt
	if _still != "": get_viewport().disable_3d = wait > 0.0 or _sf % 70 < 38 or _sf % 70 > 50      # (seconds a frame here)
	if Game.story: (Game.story as Node).process_mode = Node.PROCESS_MODE_DISABLED
	if wait > 0.0: return
	if _still != "": _shoot(dt, pl); return
	if _play: _roam(dt, pl); return
	t += dt
	var cam := get_viewport().get_camera_3d()
	if i >= 0:
		Game.cam.yaw = spots[i][1]; Game.cam.pitch = spots[i][2]; Game.cam.look_idle = 0.0
	if t < 0.7: return
	if i >= 0:
		var chest: Vector3 = pl.global_position + Vector3(0, 1.2, 0)
		var d := cam.global_position.distance_to(chest)
		sum += d; least = minf(least, d)
		if d < 0.6:
			near += 1
			var q := PhysicsShapeQueryParameters3D.new(); var s := SphereShape3D.new(); s.radius = 0.45; q.shape = s; q.collision_mask = 1; q.exclude = [pl.get_rid()]
			q.transform = Transform3D(Basis(), cam.global_position)
			var who := ""
			for h in pl.get_world_3d().direct_space_state.intersect_shape(q, 6):
				var c: Node = h.collider; who += " %s%s" % [c.get_path().get_concatenated_names().trim_prefix("root/Main/Level/"), c.get_meta_list()]
			held[who] = held.get(who, 0) + 1
			if near < 25: print("[w723] %.2f m, Vesk %s yaw %.2f pitch %.2f, lens %s, by%s" % [d, pl.global_position.snapped(Vector3.ONE * 0.01), spots[i][1], spots[i][2], cam.global_position.snapped(Vector3.ONE * 0.01), who])
	i += 1; t = 0.0
	if i >= spots.size():
		print("[w723] lens nearer than 0.6 m in %d of %d views, nearest %.2f m, mean %.2f m" % [near, spots.size(), least, sum / spots.size()])
		for k in held: print("[w723]  held by%s: %d" % [k, held[k]])
		get_tree().quit(); set_process(false); return
	pl.global_position = spots[i][0]; pl.velocity = Vector3.ZERO
	Game.cam.yaw = spots[i][1]; Game.cam.pitch = spots[i][2]; Game.cam.snap(pl)

var _play := false
var _area := Rect2(12.6, 18.0, 8.9, 9.0)
var _start := Vector3(20.1, 12.3, 22.5)
var _len := 40.0
var _rng := RandomNumberGenerator.new()
var _run := 0.0
var _turn := 0.0
var _leg := 0.0
var _close := 0.0
var _spells := 0
var _spell := {}
var _keys := ["move_forward", "move_back", "move_left", "move_right"]

func _roam(dt: float, pl) -> void:
	if _run == 0.0: _rng.seed = 723 + int(_part); pl.global_position = _start; Game.cam.snap(pl)
	_run += dt; _leg -= dt
	var p: Vector3 = pl.global_position
	if not _area.has_point(Vector2(p.x, p.z)) or p.y < _start.y - 0.8: pl.global_position = _start; pl.velocity = Vector3.ZERO; Game.cam.snap(pl); _spell = {}
	Input.action_release("jump")
	if _leg <= 0.0:
		_leg = _rng.randf_range(0.25, 0.9)
		for k in _keys: Input.action_release(k)
		if _rng.randf() < 0.85: Input.action_press(_keys[[0, 0, 0, 1, 2, 3][_rng.randi() % 6]])
		_turn = _rng.randf_range(-4.0, 4.0) if _rng.randf() < 0.6 else 0.0
		Game.cam.pitch = _rng.randf_range(-0.4, 0.45)
		if _rng.randf() < 0.45: Input.action_press("jump")
	Game.cam.yaw += _turn * dt; Game.cam.look_idle = 0.0
	var cam := get_viewport().get_camera_3d()
	var d := cam.global_position.distance_to(p + Vector3(0, 1.2, 0))
	least = minf(least, d); sum += d; i += 1
	if d < 0.6 and _run > 1.0:
		_close += dt
		if _spell.is_empty(): _spell = {d = 9.0, t = 0.0}
		_spell.t += dt
		if d < _spell.d:
			var g: Vector3 = Game.cam.pitch_node.global_position
			_spell.d = d; _spell.s = "Vesk %s (up speed %.1f), lens %s, pivot %s, boom %.2f of %s, yaw %.2f pitch %.2f, wall behind %s" % [p.snapped(Vector3.ONE * 0.01), pl.velocity.y, cam.global_position.snapped(Vector3.ONE * 0.01), g.snapped(Vector3.ONE * 0.01), Game.cam._boom_len, _behind(pl, g), Game.cam.yaw, Game.cam.pitch, _who]
	elif not _spell.is_empty():
		_spells += 1
		if _spells < 30: print("[w723] %.2f m for %.2f s: %s" % [_spell.d, _spell.t, _spell.s])
		_spell = {}
	if _run >= _len:
		print("[w723] play %.0f s: lens within 0.6 m %.2f s in %d spells, nearest %.2f m, mean %.2f m" % [_run, _close, _spells, least, sum / i])
		for k in _keys: Input.action_release(k)
		get_tree().quit(); set_process(false)

var _who := ""
func _behind(pl, g: Vector3) -> float:
	var dir: Vector3 = Game.cam.pitch_node.global_basis.z
	var q := PhysicsShapeQueryParameters3D.new(); var s := SphereShape3D.new(); s.radius = 0.16; q.shape = s; q.collision_mask = 1; q.exclude = Game.cam._ex
	q.transform = Transform3D(Basis(), g); q.motion = dir * 4.3
	var r: PackedFloat32Array = pl.get_world_3d().direct_space_state.cast_motion(q)
	_who = "-"
	if r[0] < 1.0:
		q.transform.origin = g + dir * 4.3 * r[1]; q.motion = Vector3.ZERO
		var h: Dictionary = pl.get_world_3d().direct_space_state.get_rest_info(q)
		if h: _who = "%s n %s" % [instance_from_id(h.collider_id).get_path().get_concatenated_names().trim_prefix("root/Main/Level/"), (h.normal as Vector3).snapped(Vector3.ONE * 0.1)]
	return snappedf(4.3 * r[0], 0.01)

var _still := ""
var _sf := 0
var _yaw := 2.9
func _shoot(_dt: float, pl) -> void:
	const W := preload("res://scripts/level/w723/w723.gd")
	const LONG := 70
	const SHOTS := [42, 44, 46, 49]
	var run := _sf / LONG; var f := _sf % LONG
	_sf += 1
	if run > 1: get_tree().quit(); set_process(false); return
	Game.cam.yaw = _yaw; Game.cam.pitch = 0.09; Game.cam.look_idle = 0.0
	if f == 0: W.ON = run == 1; pl.global_position = Vector3(19.6, 12.25, 22.5); pl.velocity = Vector3.ZERO; Game.cam.snap(pl)
	Input.action_release("jump")
	if f == 40: Input.action_press("jump")
	if f < 40: return
	var d := get_viewport().get_camera_3d().global_position.distance_to(pl.global_position + Vector3(0, 1.2, 0))
	if d < 0.6 or f in SHOTS: print("[w723] still yaw %.1f %s f %d lens %.2f m" % [_yaw, "on" if run else "off", f, d])
	if f in SHOTS and DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s_%s_%d.png" % [_still, "on" if run else "off", f])
