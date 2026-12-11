extends Node
## ride276 probe (`--ride276-probe[=out]`, with --no-title --no-cutscenes --no-bots --no-capture --save=<scratch>):
## rides every ride in level 1 the way a player would and writes a per-ride checklist. Rides: the level's movers
## (level_skyharbor.moving_platform: causeway slider, yard pallet, cargo lift, junkyard lookout, mast lift) and every
## conveyor deck (a StaticBody3D with a constant_linear_velocity). Tests per mover, each from a fresh start at end A:
##   stand     no input for a whole cycle: slide on the deck (m), fell off / through, camera inside a solid or under the
##             deck, Dodger's worst distance
##   walk      walking about the deck (a new spot every 0.8 s) for a whole cycle: falls, slide
##   jump      a full jump with the stick at rest at the ride's top speed: where he lands against the deck (m), on it?
##   hopjump   the same with a double jump (longest air time)
##   off_stop  at end B, walk off towards the nearest floor: lands on the floor? (and the dwell: s the deck is still)
##   off_mid   at top speed, jump towards the nearest floor beside the line: lands / falls (information)
## Conveyors: stand 2 s (moved m against belt speed x time), then walk against the belt.
## Prints "[ride276]" rows, writes them to out, quits.

var out := "user://ride276.txt"
var rows: PackedStringArray = []
var L: Node
var P: CharacterBody3D
var cam: Camera3D
var dg: Node
var fell := false
var only := ""
var trace := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ride276-probe="): out = a.substr(16)
		if a.begins_with("--ride276-only="): only = a.substr(15)
		if a == "--ride276-trace": trace = true
	_run.call_deferred()

func _row(s: String) -> void:
	rows.append(s); print("[ride276] ", s)

func _rel() -> void:
	for a in ["move_forward", "jump", "move_left", "move_right", "move_back", "dash"]: Input.action_release(a)

func _frames(n: int) -> void:
	for i in n: await get_tree().physics_frame

func _secs(s: float) -> void:
	await _frames(int(s * Engine.physics_ticks_per_second))

func _run() -> void:
	while Game.player == null or Game.level == null or Game.main == null: await get_tree().physics_frame
	await _secs(3.0)
	L = Game.level; P = Game.player
	Game.complete("dodger_launch"); Game.complete("junkyard")
	dg = Game.main.get_node_or_null("Dodger")
	if dg and dg.get("state") == "crashed":
		dg.state = "follow"
		if dg.get("drone"): dg.drone.global_position = P.global_position + Vector3(1, 2, 0)
	Game.player_fell.connect(func(): fell = true)
	Game.input_locked = false
	for m in L.movers:
		if only == "" or only == _name(m): await _mover(m)
	if only == "" or only == "belts": for b in _belts():
		await _belt(b)
	_row("done")
	var f := FileAccess.open(out, FileAccess.WRITE)
	if f: f.store_string("\n".join(rows) + "\n")
	get_tree().quit()

# ---------------------------------------------------------------- helpers
func _name(m: Dictionary) -> String:
	return str(m.id) if str(m.id) != "" else "causeway_slider"

func _size(m: Dictionary) -> Vector3:
	for c in (m.body as Node).get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D: return ((c as CollisionShape3D).shape as BoxShape3D).size
	return Vector3(4, 0.6, 4)

func _top(m: Dictionary) -> float:
	return (m.body as Node3D).global_position.y + _size(m).y * 0.5

## local offset of Vesk on the deck (x, z) and his height over the deck top
func _rel_pos(m: Dictionary) -> Vector3:
	var bp: Vector3 = (m.body as Node3D).global_position
	return Vector3(P.global_position.x - bp.x, P.global_position.y - _top(m), P.global_position.z - bp.z)

func _on_deck(m: Dictionary, r: Vector3) -> bool:
	var s := _size(m)
	return absf(r.x) < s.x * 0.5 + 0.2 and absf(r.z) < s.z * 0.5 + 0.2 and absf(r.y) < 0.4

func _start(m: Dictionary, t0 := 0.0) -> void:
	var was: bool = m.powered
	m.powered = true; m.t = t0
	var u := 0.5 - 0.5 * cos(t0 / float(m.period) * TAU)
	(m.body as Node3D).position = (m.a as Vector3).lerp(m.b, u)
	_rel()
	fell = false
	await _frames(2)
	P.velocity = Vector3.ZERO
	P.global_position = (m.body as Node3D).global_position + Vector3(0, _size(m).y * 0.5 + 0.05, 0)
	P.respawn_pos = P.global_position
	if dg and dg.get("drone"): dg.drone.global_position = P.global_position + Vector3(1.2, 2.0, 0.5)
	# let the camera and Dodger settle on the parked deck first (a teleport's catch-up is not the ride's)
	m.powered = false
	await _secs(1.2)
	m.powered = true

func _speed(m: Dictionary) -> float:
	return (m.b - m.a).length() * PI / float(m.period)

## the deck's own velocity (finite difference over its schedule)
func _deck_vel(m: Dictionary) -> Vector3:
	var u0 := 0.5 - 0.5 * cos(float(m.t) / float(m.period) * TAU)
	var u1 := 0.5 - 0.5 * cos((float(m.t) + 0.01) / float(m.period) * TAU)
	return ((m.a as Vector3).lerp(m.b, u1) - (m.a as Vector3).lerp(m.b, u0)) / 0.01

func _cam_check(m: Dictionary, acc: Dictionary) -> void:
	cam = get_viewport().get_camera_3d()
	if cam == null: return
	var cp := cam.global_position
	var q := PhysicsPointQueryParameters3D.new(); q.position = cp; q.collision_mask = 1; q.exclude = [P.get_rid()]
	var hit := P.get_world_3d().direct_space_state.intersect_point(q, 1)
	if not hit.is_empty(): acc.cam_in = int(acc.get("cam_in", 0)) + 1
	var bp: Vector3 = (m.body as Node3D).global_position
	var s := _size(m)
	if cp.y < _top(m) - 0.15 and cp.y > _top(m) - s.y - 2.0 and absf(cp.x - bp.x) < s.x * 0.5 + 0.3 and absf(cp.z - bp.z) < s.z * 0.5 + 0.3:
		acc.cam_under = int(acc.get("cam_under", 0)) + 1
	# the view line Vesk -> camera through the deck itself
	var rq := PhysicsRayQueryParameters3D.create(P.global_position + Vector3(0, 1.2, 0), cp); rq.exclude = [P.get_rid()]
	var rh := P.get_world_3d().direct_space_state.intersect_ray(rq)
	if not rh.is_empty() and rh.collider == m.body: acc.cam_deck = int(acc.get("cam_deck", 0)) + 1
	if dg and dg.get("drone"):
		var dd: float = (dg.drone as Node3D).global_position.distance_to(P.global_position)
		acc.dodger_max = maxf(float(acc.get("dodger_max", 0.0)), dd)
		if dd > 9.0: acc.dodger_far = int(acc.get("dodger_far", 0)) + 1
	acc.frames = int(acc.get("frames", 0)) + 1
	var h := cp.y - _top(m)
	acc.cam_lo = minf(float(acc.get("cam_lo", 99.0)), h); acc.cam_hi = maxf(float(acc.get("cam_hi", -99.0)), h)

## the nearest floor beside the deck at the deck's height (not the deck): direction, or ZERO
func _floor_dir(m: Dictionary) -> Vector3:
	var bp: Vector3 = (m.body as Node3D).global_position
	var top := _top(m)
	var ss := P.get_world_3d().direct_space_state
	var best := Vector3.ZERO; var bd := 99.0
	for k in 16:
		var a := k * TAU / 16.0
		var dir := Vector3(sin(a), 0, cos(a))
		for r in [3.0, 4.0, 5.0, 6.0]:
			var p: Vector3 = bp + dir * float(r)
			var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, top + 1.5, p.z), Vector3(p.x, top - 1.0, p.z)); q.collision_mask = 1
			q.exclude = [P.get_rid(), (m.body as CollisionObject3D).get_rid()]
			var h := ss.intersect_ray(q)
			if not h.is_empty() and h.normal.y > 0.8:
				if float(r) < bd: bd = float(r); best = dir
				break
	return best

func _steer(to: Vector3) -> void:
	var d := to - P.global_position; d.y = 0
	if d.length() < 0.35: Input.action_release("move_forward"); return
	Game.cam.yaw = atan2(d.x, d.z)
	Input.action_press("move_forward")

# ---------------------------------------------------------------- movers
func _mover(m: Dictionary) -> void:
	var nm := _name(m)
	var dist: float = (m.b - m.a).length()
	var vert: bool = absf((m.b - m.a).y) > 0.7 * dist
	_row("== %s: %.1f m %s, period %.1f s, top speed %.1f m/s, deck %s" % [nm, dist, "up/down" if vert else "across", m.period, _speed(m), _size(m)])
	# dwell at each end: seconds per cycle the deck moves slower than 0.3 m/s
	var still := 0.0
	for i in 400:
		var tt: float = float(i) / 400.0 * float(m.period)
		var u0 := 0.5 - 0.5 * cos(tt / float(m.period) * TAU); var u1 := 0.5 - 0.5 * cos((tt + 0.01) / float(m.period) * TAU)
		if (((m.a as Vector3).lerp(m.b, u1) - (m.a as Vector3).lerp(m.b, u0)) / 0.01).length() < 0.3: still += float(m.period) / 400.0
	_row("  stop dwell: %.2f s per end" % (still * 0.5))
	var was: bool = m.powered
	# stand
	await _start(m)
	var r0 := _rel_pos(m)
	var acc := {}
	var slide := 0.0; var off := false; var through := false
	for i in int(float(m.period) * 60.0):
		await get_tree().physics_frame
		var r := _rel_pos(m)
		if trace and i % 15 == 0:
			var fc = null
			for k in P.get_slide_collision_count():
				var c := P.get_slide_collision(k)
				if c.get_normal().y > 0.7: fc = c.get_collider()
			if fc and fc is StaticBody3D and i == 0:
				var mi = fc.get_parent()
				_row("    floor under A: %s at %s mesh %s aabb %s" % [mi.name, mi.global_position, (mi as MeshInstance3D).mesh.get_class() if mi is MeshInstance3D else "-", (mi as MeshInstance3D).get_aabb() if mi is MeshInstance3D else "-"])
			_row("    t %.2f pv %s rel %s deck %s vesk %s floor %s on %s" % [i / 60.0, P.get_platform_velocity(), r, (m.body as Node3D).global_position, P.global_position, P.is_on_floor(), (str(fc.name) + " " + str(fc.get_path()).right(60)) if fc else "-"])
		if _on_deck(m, r): slide = maxf(slide, Vector2(r.x - r0.x, r.z - r0.z).length())
		elif r.y < -0.6: through = true
		else: off = true
		_cam_check(m, acc)
		if trace and i % 10 == 0 and cam: _row("    cam %.2f  cam.y %.2f top %.2f vesk.y %.2f pv.y %.2f" % [i / 60.0, cam.global_position.y, _top(m), P.global_position.y, P.get_platform_velocity().y])
		if fell: break
	_row("  stand    slide %.2f m  fell %s  off-deck %s  through %s  | camera in a solid %d, under the deck %d, view through the deck %d of %d frames, lens height over the deck %.2f..%.2f m | Dodger worst %.1f m, >9 m %d frames" % [
		slide, fell, off, through, acc.get("cam_in", 0), acc.get("cam_under", 0), acc.get("cam_deck", 0), acc.get("frames", 0), acc.get("cam_lo", 0.0), acc.get("cam_hi", 0.0), acc.get("dodger_max", 0.0), acc.get("dodger_far", 0)])
	# walk about
	await _start(m)
	var falls := 0; var t_ := 0.0; var tgt := Vector3.ZERO
	acc = {}
	for i in int(float(m.period) * 60.0):
		await get_tree().physics_frame
		t_ += 1.0 / 60.0
		if t_ > 0.8:
			t_ = 0.0
			var s := _size(m) * 0.5 - Vector3(0.7, 0, 0.7)
			tgt = Vector3(randf_range(-s.x, s.x), 0, randf_range(-s.z, s.z))
		_steer((m.body as Node3D).global_position + tgt)
		_cam_check(m, acc)
		if fell or not _on_deck(m, _rel_pos(m)) and _rel_pos(m).y < -1.0:
			falls += 1; break
	_rel()
	_row("  walk     fell %s (%d)  | camera in a solid %d, under the deck %d, view through the deck %d of %d frames" % [falls > 0, falls, acc.get("cam_in", 0), acc.get("cam_under", 0), acc.get("cam_deck", 0), acc.get("frames", 0)])
	# jumps at top speed
	for kind in ["jump", "hopjump"]:
		await _start(m, float(m.period) * 0.25 - 0.5)
		await _secs(0.5)
		var rj := _rel_pos(m)
		var dv := _deck_vel(m)
		Input.action_press("jump"); await _secs(0.3); Input.action_release("jump")
		if kind == "hopjump":
			await _secs(0.1); Input.action_press("jump"); await _secs(0.3); Input.action_release("jump")
		var air := 0.6
		var landed := false
		for i in 240:
			await get_tree().physics_frame
			air += 1.0 / 60.0
			if P.is_on_floor() and air > 0.7: landed = true; break
			if fell: break
		var rl := _rel_pos(m)
		var on := landed and _on_deck(m, rl)
		_row("  %-8s deck moving %.1f m/s: %s, %.2f m from take-off spot on the deck after %.1f s in the air" % [kind, Vector2(dv.x, dv.z).length() if not vert else absf(dv.y), "landed on the deck" if on else ("FELL" if fell else "landed OFF the deck"), Vector2(rl.x - rj.x, rl.z - rj.z).length(), air])
	# off at the stop (B)
	await _start(m, float(m.period) * 0.5 - 0.6)
	await _secs(0.6)
	var fd := _floor_dir(m)
	if fd == Vector3.ZERO:
		_row("  off_stop  no floor beside end B")
	else:
		var goal: Vector3 = P.global_position + fd * 6.0
		for i in 150:
			await get_tree().physics_frame
			_steer(goal)
			if fell: break
		_rel()
		await _secs(0.4)
		_row("  off_stop  walked off at B: %s" % ("FELL" if fell else ("on the floor" if P.is_on_floor() and not _on_deck(m, _rel_pos(m)) else "still on the deck / in the air")))
	# off mid-way (information)
	await _start(m, float(m.period) * 0.25 - 0.3)
	await _secs(0.3)
	fd = _floor_dir(m)
	if fd == Vector3.ZERO:
		_row("  off_mid   open sky on both sides mid-way (a jump off is a fall: by design)")
	else:
		Game.cam.yaw = atan2(fd.x, fd.z)
		Input.action_press("move_forward"); Input.action_press("jump"); await _secs(0.3); Input.action_release("jump")
		for i in 120:
			await get_tree().physics_frame
			if fell or P.is_on_floor(): break
		_rel()
		_row("  off_mid   jumped off mid-way toward the floor beside: %s" % ("FELL" if fell else "landed"))
	_rel()
	m.powered = was
	if not was: m.t = 0.0; (m.body as Node3D).position = m.a

# ---------------------------------------------------------------- conveyors
func _belts() -> Array:
	var outb := []
	for b in get_tree().root.find_children("*", "StaticBody3D", true, false):
		var v: Vector3 = (b as StaticBody3D).constant_linear_velocity
		if v.length() > 0.1: outb.append(b)
	return outb

func _belt(b: StaticBody3D) -> void:
	var v := b.constant_linear_velocity
	var ext := Vector3(2, 0.4, 2)
	var off := Vector3.ZERO
	for c in b.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
			ext = ((c as CollisionShape3D).shape as BoxShape3D).size; off = (c as CollisionShape3D).position
	var basis := b.global_transform.basis
	var centre := b.global_transform * off
	var top := centre.y + ext.y * 0.5
	# start upstream of the centre
	var dir := Vector3(v.x, 0, v.z).normalized()
	_rel(); fell = false
	P.velocity = Vector3.ZERO
	P.global_position = Vector3(centre.x, top + 0.05, centre.z) - dir * 1.5
	P.respawn_pos = P.global_position
	await _frames(3)
	var p0 := P.global_position
	await _secs(2.0)
	var moved := P.global_position - p0; moved.y = 0
	var want := Vector3(v.x, 0, v.z) * 2.0
	_row("== belt %s at %s, %.1f m/s: standing 2 s moved %.2f m of %.2f (%.0f%%)%s" % [b.name, Vector3(snappedf(centre.x, 0.1), snappedf(top, 0.1), snappedf(centre.z, 0.1)), v.length(),
		moved.dot(dir), want.length(), 100.0 * moved.dot(dir) / maxf(0.01, want.length()), "  FELL" if fell else ""])
