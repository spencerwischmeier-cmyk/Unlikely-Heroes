extends Node
## Headless camera test (`--camera-test`): drives the real camera rig along a scripted path (Vesk's own
## physics paused, positions set frame by frame at 60 Hz) far out in the sky beside some test walls, once
## with the camera polish off and once with it on, and prints measurable numbers for each:
##   jerk     camera position second difference per frame (mean / max, mm) - jitter and snaps
##   turn     max view rotation per frame (deg)
##   bob      camera height peak-to-peak while hopping / climbing steps on flat ground (m)
##   drop     how far Vesk sinks below the view centre on a long fall (m) and frames he leaves the frame
##   occl     frames Vesk's chest is hidden from the lens, frames the lens is inside a wall, max boom pop
##   fight    share of frames with every bot on screen, and how far the view moved per frame
##   recentre yaw error left after 3 s of jumping along a run started 0.7 rad off
## Ends with a few PASS/FAIL checks on the polished numbers, then quits (exit code 1 if any check fails).
##   godot --headless --path . -- --no-title --no-bots --no-capture --no-cutscenes --camera-test

class FakeBot extends Node3D:
	var dead := false
	func center() -> Vector3: return global_position + Vector3(0, 1.0, 0)

var on := OS.get_cmdline_user_args().has("--camera-test")
var t := 0.0
var stage := 0
var O := Vector3(4000, 400, 4000)
var cam: Node3D
var p: CharacterBody3D
var dt := 1.0 / 60.0
var bots: Array = []
var res := {}
var mode := ""
# per-case accumulators
var _prev := Vector3.ZERO
var _prev2 := Vector3.ZERO
var _prevb := Basis()
var _n := 0
var _jerk_sum := 0.0
var _jerk_max := 0.0
var _turn_max := 0.0
var _ymin := INF
var _ymax := -INF
var _boom_prev := -1.0
var _boom_pop := 0.0
var _hidden := 0
var _inside := 0
var _off := 0
var _sink := 0.0
var _vy_max := 0.0
var _all_in := 0
var _frames := 0
var _sq := PhysicsShapeQueryParameters3D.new()
var _ball := SphereShape3D.new()

func _ready() -> void:
	if not on:
		set_physics_process(false); return
	_ball.radius = 0.06
	res["_num"] = {}
	_sq.shape = _ball; _sq.collision_mask = 1

func _physics_process(delta: float) -> void:
	t += delta
	if stage == 0:
		if t < 1.5 or Game.player == null or Game.cam == null: return
		p = Game.player; cam = Game.cam
		p.set_physics_process(false)
		_build()
		stage = 1
		return
	if stage == 1:
		stage = 2   # one physics step for the walls to register
		return
	if stage == 2:
		for m in [false, true]:
			cam.polish = m
			mode = "on" if m else "off"
			_run_all()
		var fails := _report()
		stage = 3
		get_tree().quit(mini(fails, 1))

func _box(at: Vector3, size: Vector3) -> void:
	var b := StaticBody3D.new(); b.collision_layer = 1
	var cs := CollisionShape3D.new(); var sh := BoxShape3D.new(); sh.size = size; cs.shape = sh
	b.add_child(cs); add_child(b); b.global_position = O + at

func _build() -> void:
	_box(Vector3(0, -0.5, 0), Vector3(1, 1, 1)) # keeps the test pad's origin (nothing stands on it)
	# the ground a long drop lands on
	_box(Vector3(0, -14.5, 30), Vector3(12, 1, 50))
	# occlusion: a thin pillar between the lens and a walk across (Vesk at z = 0, lens at -z behind him)
	_box(Vector3(40, 1.5, -2.2), Vector3(0.35, 6, 0.35))
	# a wall he backs up to, so the boom must pull in
	_box(Vector3(80, 2.5, -3.2), Vector3(14, 8, 0.5))

func _reset(at: Vector3, y0: float) -> void:
	cam.yaw = y0; cam.pitch = -0.08; cam.look_idle = 9.0; cam.shake = 0.0; cam.kick = 0.0
	cam.lead = Vector3.ZERO; cam.dip = 0.0; cam.slide_drop = 0.0; cam.fov_kick = 0.0
	cam._boom_len = 4.3; cam._occl_t = 0.0; cam._zoom = Vector2.ZERO; cam._fo = Vector3.ZERO; cam._fo_v = Vector3.ZERO
	cam._lead_v = Vector3.ZERO; cam._boom_v = 0.0; cam._tilt = Vector2.ZERO; cam._clear_t = 0.0; cam._thr_w = 0.0; cam._quiet_t = 9.0; cam._scan_t = 0.0
	p.global_position = O + at; p.velocity = Vector3.ZERO; p.grounded = true; p.riding = false
	p.aim_hold = 0.0; p.using_pad = false; p.cam_hold = 0.0; p.vis_off = Vector3.ZERO; p.land_t = 0.0; p.sliding = false
	cam._fall_from = p.global_position.y; cam._ground_y = -INF
	cam.snap(p)
	for i in 30: cam.update(dt, p)   # settle
	_n = 0; _jerk_sum = 0.0; _jerk_max = 0.0; _turn_max = 0.0; _ymin = INF; _ymax = -INF
	_boom_prev = -1.0; _boom_pop = 0.0; _hidden = 0; _inside = 0; _off = 0; _sink = 0.0; _vy_max = 0.0; _all_in = 0; _frames = 0

func _step(pos: Vector3, vel: Vector3, grounded: bool) -> void:
	p.global_position = O + pos; p.velocity = vel; p.grounded = grounded
	cam.update(dt, p)
	var c: Camera3D = cam.camera
	# the SpringArm3D only moves its child in its own physics tick, so place the lens where it will put it
	# (the arm never collides: camera_rig.gd sets spring_length itself)
	var cp: Vector3 = cam.pitch_node.global_transform * Vector3(0, 0, cam.arm.spring_length)
	c.global_position = cp
	if _n >= 2:
		var j := (cp - 2.0 * _prev + _prev2).length() * 1000.0
		_jerk_sum += j; _jerk_max = maxf(_jerk_max, j)
		var q := Quaternion(_prevb.orthonormalized()).inverse() * Quaternion(c.global_basis.orthonormalized())
		_turn_max = maxf(_turn_max, rad_to_deg(q.get_angle()))
	_prev2 = _prev; _prev = cp; _prevb = c.global_basis; _n += 1
	_ymin = minf(_ymin, cp.y); _ymax = maxf(_ymax, cp.y)
	var bl: float = cam.arm.spring_length
	if _boom_prev >= 0.0: _boom_pop = maxf(_boom_pop, absf(bl - _boom_prev))
	_boom_prev = bl
	var chest := p.global_position + Vector3(0, 1.1, 0)
	var space := p.get_world_3d().direct_space_state
	var rq := PhysicsRayQueryParameters3D.create(cp, chest, 1, [p.get_rid()])
	if space.intersect_ray(rq): _hidden += 1
	_sq.transform = Transform3D(Basis(), cp)
	if not space.intersect_shape(_sq, 1).is_empty(): _inside += 1
	if not _in_view(c, chest): _off += 1
	if _n >= 2: _vy_max = maxf(_vy_max, absf(cp.y - _prev2.y) / dt)
	# how far below the screen centre line Vesk sits (positive = sinking out the bottom)
	var to := chest - cp
	var fwd := -c.global_basis.z
	var up := c.global_basis.y
	if to.dot(fwd) > 0.1: _sink = maxf(_sink, -to.dot(up))
	if not bots.is_empty():
		_frames += 1
		var all := true
		for b in bots: if not _in_view(c, b.center()): all = false
		if all: _all_in += 1

## in front of the lens and inside its view cone (headless has no real frustum; 16:9 assumed)
func _in_view(c: Camera3D, pt: Vector3) -> bool:
	var l := c.global_transform.affine_inverse() * pt
	if l.z > -0.1: return false
	var tv := tan(deg_to_rad(c.fov) * 0.5)
	return absf(l.y / -l.z) <= tv and absf(l.x / -l.z) <= tv * 16.0 / 9.0

func _put(k: String, v: String) -> void:
	if not res.has(k): res[k] = {}
	res[k][mode] = v

func _jerk() -> String:
	return "jerk mean %.2f max %.2f mm, turn max %.2f deg" % [_jerk_sum / maxf(1.0, float(_n - 2)), _jerk_max, _turn_max]

func _run_all() -> void:
	# --- run: straight, a 90 degree turn, stop ---
	_reset(Vector3(0, 0, 0), 0.0)
	var x := Vector3.ZERO
	for i in 240:
		var v := Vector3(0, 0, 9) if i < 90 else (Vector3(9, 0, 0) if i < 180 else Vector3.ZERO)
		x += v * dt; _step(x, v, true)
	_put("run", _jerk())
	res["_num"]["run_jerk_" + mode] = _jerk_max
	# --- hops: small hops on and off 0.5 m crates (ground alternates 0 / 0.5 m every 2.1 m) ---
	_reset(Vector3(0, 0, 0), 0.0)
	x = Vector3.ZERO
	var vy := 0.0; var air := false; var wait := 0.1
	for i in 300:
		wait -= dt
		var gy := 0.5 if int(floorf(x.z / 2.1)) % 2 == 1 else 0.0
		if not air and wait <= 0.0: vy = sqrt(2.0 * 28.0 * 0.9); air = true
		if air:
			vy -= 28.0 * dt; x.y += vy * dt
			if vy < 0.0 and x.y <= gy: x.y = gy; air = false; vy = 0.0; wait = 0.2
		else:
			x.y = gy
		x.z += 7.0 * dt
		_step(x, Vector3(0, vy, 7), not air)
	_put("hops", "cam y speed max %.2f m/s, %s" % [_vy_max, _jerk()])
	res["_num"]["hop_bob_" + mode] = _vy_max
	# --- steps: five 0.25 m kerbs, then flat ---
	_reset(Vector3(0, 0, 0), 0.0)
	x = Vector3.ZERO
	for i in 240:
		x.z += 6.0 * dt
		x.y = 0.25 * clampf(floorf(x.z / 2.0), 0.0, 5.0)
		_step(x, Vector3(0, 0, 6), true)
	_put("steps", "cam y speed max %.2f m/s, %s" % [_vy_max, _jerk()])
	res["_num"]["step_jerk_" + mode] = _jerk_max
	# --- drop: run off a ledge, fall 14 m ---
	_reset(Vector3(0, 0, 0), 0.0)
	x = Vector3.ZERO; vy = 0.0
	var landed := false
	for i in 240:
		var g := x.y <= -14.0 and i > 20
		if i > 20 and not g:
			vy -= 28.0 * dt; x.y = maxf(-14.0, x.y + vy * dt)
		if x.y <= -14.0: vy = 0.0
		x.z += 6.0 * dt
		_step(x, Vector3(0, vy, 6), i <= 20 or g)
	_put("drop", "sink %.2f m, off-frame %d, %s" % [_sink, _off, _jerk()])
	res["_num"]["drop_off_" + mode] = _off
	# --- occlusion 1: walk across behind a thin pillar ---
	_reset(Vector3(34, 0, 0), 0.0)
	x = Vector3(34, 0, 0)
	for i in 200:
		x.x += 3.5 * dt
		_step(x, Vector3(3.5, 0, 0), true)
	_put("pillar", "hidden %d fr, lens-in-wall %d, boom pop %.3f m, %s" % [_hidden, _inside, _boom_pop, _jerk()])
	res["_num"]["pillar_pop_" + mode] = _boom_pop
	res["_num"]["pillar_inside_" + mode] = _inside
	# --- occlusion 2: back up to a wall, stand, walk away ---
	_reset(Vector3(80, 0, 2.0), 0.0)
	x = Vector3(80, 0, 2.0)
	for i in 240:
		var vz := -3.0 if i < 80 else (0.0 if i < 140 else 4.0)
		x.z = maxf(x.z + vz * dt, -2.4)
		_step(x, Vector3(0, 0, vz), true)
	_put("wall", "hidden %d fr, lens-in-wall %d, boom pop %.3f m, %s" % [_hidden, _inside, _boom_pop, _jerk()])
	res["_num"]["wall_pop_" + mode] = _boom_pop
	res["_num"]["wall_inside_" + mode] = _inside
	# --- fight: four bots ahead and to the right, then they're gone ---
	_reset(Vector3(120, 0, 0), 0.0)
	for off in [Vector3(5, 0, 6), Vector3(8, 0, 3), Vector3(-2, 0, 9), Vector3(9, 0, 8)]:
		var b := FakeBot.new(); add_child(b); b.global_position = O + Vector3(120, 0, 0) + off
		b.add_to_group("bots"); bots.append(b)
	x = Vector3(120, 0, 0)
	var moved := 0.0
	_step(x, Vector3.ZERO, true)
	var c0: Vector3 = cam.camera.global_position
	for i in 300:
		_step(x, Vector3.ZERO, true)
	moved = (cam.camera.global_position - c0).length()
	_put("fight", "all bots on screen %d%%, view moved %.2f m, zoom %.2f m, %s" % [int(100.0 * _all_in / maxf(1, _frames)), moved, cam._zoom.x, _jerk()])
	res["_num"]["fight_in_" + mode] = 100.0 * _all_in / maxf(1, _frames)
	res["_num"]["fight_jerk_" + mode] = _jerk_max
	for b in bots: b.remove_from_group("bots"); b.queue_free()
	bots.clear()
	_n = 0; _jerk_sum = 0.0; _jerk_max = 0.0; _turn_max = 0.0
	for i in 240: _step(x, Vector3.ZERO, true)
	_put("after", "zoom left %.2f m, %s" % [cam._zoom.x, _jerk()])
	# --- recentre: jumping along a run started 0.7 rad off ---
	_reset(Vector3(160, 0, 0), 0.7)
	x = Vector3(160, 0, 0); vy = 0.0; air = false
	for i in 180:
		if not air: vy = 9.4; air = true
		vy -= 28.0 * dt; x.y += vy * dt
		if x.y <= 0.0: x.y = 0.0; air = false
		x.z += 8.0 * dt
		_step(x, Vector3(0, vy, 8), not air)
	_put("recentre", "yaw error %.2f rad (start 0.70)" % absf(angle_difference(cam.yaw, 0.0)))

func _report() -> int:
	for k in res:
		if k == "_num": continue
		print("[cam-test] %-8s off: %s" % [k, res[k].get("off", "-")])
		print("[cam-test] %-8s on : %s" % [k, res[k].get("on", "-")])
	var n: Dictionary = res["_num"]
	var checks := [
		["pillar: boom pop under a quarter of before", n.pillar_pop_on < n.pillar_pop_off * 0.25],
		["long drop keeps Vesk in frame", n.drop_off_on == 0],
		["no lens inside walls", n.pillar_inside_on + n.wall_inside_on == 0],
		["wall pull-in has no pop (< 0.6 m/frame)", n.wall_pop_on < 0.6],
		["hop/crate bob gentler than before (cam y speed)", n.hop_bob_on <= n.hop_bob_off + 0.001],
		["fight keeps bots framed at least as well", n.fight_in_on >= n.fight_in_off],
		["fight framing has no snap (jerk < 30 mm)", n.fight_jerk_on < 30.0],
		["run jerk not worse", n.run_jerk_on <= n.run_jerk_off * 1.15 + 1.0],
	]
	var fails := 0
	for c in checks:
		print("[cam-test] %s %s" % ["PASS" if c[1] else "FAIL", c[0]])
		if not c[1]: fails += 1
	print("[cam-test] summary: %d/%d checks pass" % [checks.size() - fails, checks.size()])
	return fails
