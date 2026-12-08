extends RefCounted
## cam136 (`--no-cam136` = off, `--cam136-log` prints where the boss sits on screen twice a second): the Crane Bot fight camera
## keeps the boss readable. boss133's recordings often had it small or out of frame (the view was left looking along the
## run, up at the gantry, with the boss behind a stack or off the edge). While a boss is up and near:
##  - a soft look target: once the view has been left alone for a beat the yaw eases until the boss is inside a
##    comfortable cone (a dead zone, so a view that already has him is never nudged, and only the part beyond the cone is
##    taken up), and the pitch lifts a little toward the cab. The player's own stick/mouse hands it straight back (look_idle
##    resets and the pull fades over about a second), and aiming or riding a rail turns it off, so you can look away.
##  - framing: the pivot leans toward the boss (a fraction of the gap, so both Vesk and the boss sit in the picture), the
##    boom runs 1 to 2 m longer with the gap and the lens opens a few degrees; all critically damped springs.
##  - wind-ups: while it slams, sprays, winds up the sweep or the quake the pull is stronger and the boom a little longer, so the
##    attack is in frame before it lands.
## The camera rig (camera_rig.gd) calls frame() after its fight framing and adds `fo`, `boom` and `fov` where it builds the
## pivot, the boom and the lens, and cam92's occlusion / fade rules and pc127's per-tick posing are untouched (all of this runs
## inside the rig's own update, in the physics tick). No allocations per frame; the boss lookup is cached.

const WIND := ["slam", "spray", "sweep_wind", "quake_wind", "drop", "crew"]
const CONE := 0.42               # rad either side of the view centre the boss may drift within before the yaw follows
const NEAR_R := 40.0             # metres: farther than this the boss is not framed

var on := not OS.get_cmdline_user_args().has("--no-cam136")
var fo := Vector3.ZERO           # pivot offset (m)
var boom := 0.0                  # extra boom (m)
var fov := 0.0                   # extra field of view (degrees)
var k := 0.0                     # 0..1 weight of the framing
var stats := { frames = 0, yaw_pulled = 0.0 }
var _fo_v := Vector3.ZERO
var _bm := Vector2.ZERO
var _fv := Vector2.ZERO
var _boss: Node3D = null
var _look_t := 0.0
var _pull := 0.0                 # 0..1 how much of the view pull is allowed right now (fades in with the view left alone)
var _log := OS.get_cmdline_user_args().has("--cam136-log")
var _log_t := 0.0

static func _spring(s: Vector2, to: float, w: float, dt: float) -> Vector2:
	var x := s.x - to
	var e := exp(-w * dt)
	var tmp := (s.y + w * x) * dt
	return Vector2(to + (x + tmp) * e, (s.y - w * tmp) * e)

func _find(cam: Node3D) -> void:
	_boss = null
	for b in cam.get_tree().get_nodes_in_group("boss"):
		if b is Node3D and b.get("dead") == false and str(b.get("state")) != "off" and b.has_method("center"):
			_boss = b
			return

func frame(dt: float, cam, p, hv: Vector2) -> void:
	if not on and not _log: return
	_look_t -= dt
	if _look_t <= 0.0:
		_look_t = 0.3
		_find(cam)
	var live: bool = _boss != null and is_instance_valid(_boss) and _boss.get("dead") == false and cam.camera.current and not Game.input_locked
	var st := str(_boss.get("state")) if live else ""
	if live and (st == "off" or st == "intro" or st == "dying"): live = false
	var pos: Vector3 = p.global_position
	var bc := Vector3.ZERO
	var to := Vector3.ZERO
	var dist := 0.0
	if live:
		bc = _boss.center()
		to = bc - pos; to.y = 0.0
		dist = to.length()
		if dist > NEAR_R: live = false
	if _log: _report(dt, cam, live, st, bc, to, p)
	if not on: live = false
	k = move_toward(k, 1.0 if live else 0.0, dt * (0.7 if live else 0.9))
	if k <= 0.0 and not live:
		fo = fo.lerp(Vector3.ZERO, 1.0 - exp(-6.0 * dt)); boom = lerpf(boom, 0.0, 1.0 - exp(-6.0 * dt)); fov = lerpf(fov, 0.0, 1.0 - exp(-6.0 * dt))
		_pull = 0.0
		return
	var wind := WIND.has(st)
	var kk := smoothstep(0.0, 1.0, k)
	# --- framing: lean the pivot toward the boss, back the boom off with the gap, open the lens a touch
	var fo_to := Vector3.ZERO
	if live and dist > 3.0:
		fo_to = (to * (0.26 if wind else 0.2)).limit_length(3.0 if wind else 2.4)
	var boom_to := 0.0
	var fov_to := 0.0
	if live:
		boom_to = clampf(0.6 + (dist - 6.0) * 0.1, 0.6, 1.9) + (0.5 if wind else 0.0)
		fov_to = clampf(2.0 + (dist - 6.0) * 0.25, 2.0, 5.0) + (1.5 if wind else 0.0)
	var wv := 1.5
	var e := exp(-wv * dt)
	var x := fo - fo_to * kk
	var tmp := (_fo_v + x * wv) * dt
	fo = fo_to * kk + (x + tmp) * e
	_fo_v = (_fo_v - tmp * wv) * e
	_bm = _spring(_bm, boom_to * kk, 1.4, dt); boom = _bm.x
	_fv = _spring(_fv, fov_to * kk, 1.6, dt); fov = _fv.x
	# --- soft look target: only while the view is left alone, never while aiming, riding a rail or flipping off a wall
	# (firing keeps the view where the shots go: then only a boss right off the edge of the screen is taken up, and gently)
	var aiming: bool = p.aim_hold > 0.0
	var free: bool = live and cam.look_idle > (0.8 if aiming else 0.5) and p.cam_hold <= 0.0 and not p.riding
	_pull = move_toward(_pull, minf(1.0, (cam.look_idle - 0.5) / 1.0) if free else 0.0, dt * (1.4 if free else 3.0))
	if free and _pull > 0.0 and dist > 2.0:
		var dd: float = angle_difference(cam.yaw, atan2(to.x, to.z))
		var cone := (0.75 if aiming else CONE) - (0.1 if wind else 0.0)
		if absf(dd) > cone:
			# beyond the cone only; a boss right behind (a deliberate look away) is pulled on more gently
			var back := 1.0 - 0.6 * smoothstep(2.2, 3.0, absf(dd))
			var rate := (1.5 if wind else 0.9) * (0.5 if aiming else 1.0) * _pull * back
			var step := (dd - signf(dd) * cone) * (1.0 - exp(-rate * dt))
			cam.yaw += step
			stats.yaw_pulled += absf(step)
		# the pitch lifts toward the cab when it sits high above the lens (a gantry, a hanging magnet)
		var up := atan2(bc.y - (pos.y + 1.6), maxf(dist, 4.0))
		var pit_to := clampf(up * 0.55 - 0.05, -0.16, 0.16)
		cam.pitch = lerpf(cam.pitch, pit_to, 1.0 - exp(-0.9 * _pull * dt))
	stats.frames += 1

func _report(dt: float, cam, live: bool, st: String, bc: Vector3, to: Vector3, p) -> void:
	_log_t -= dt
	if _log_t > 0.0 or not live: return
	_log_t = 0.5
	var sp: Vector2 = cam.camera.unproject_position(bc)
	var vs: Vector2 = cam.get_viewport().get_visible_rect().size
	var inside: bool = not cam.camera.is_position_behind(bc) and sp.x > 0.0 and sp.x < vs.x and sp.y > 0.0 and sp.y < vs.y
	print("[cam136] on=%s st=%s dist=%.1f dyaw=%.2f in_frame=%s screen=(%.2f,%.2f) k=%.2f boom=+%.2f fov=+%.1f pull=%.2f idle=%.1f aim=%.1f hold=%.1f ride=%s" % [on, st, to.length(), angle_difference(cam.yaw, atan2(to.x, to.z)), inside, sp.x / vs.x, sp.y / vs.y, k, boom, fov, _pull, cam.look_idle, p.aim_hold, p.cam_hold, p.riding])
