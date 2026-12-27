extends Node3D
## Third-person camera: over Vesk's shoulder, trails a little behind his movement, pulls in
## in front of walls, and eases in behind him while you run with a controller.
##
## Camera polish (off with `--no-camera-polish`; `--camera-test` measures it, see systems/zz_camera_test.gd):
##  - fights: the framing leans toward the nearest bots and pulls back a little when several are around,
##    then eases back once it's quiet (critically damped springs, no snaps; boss fights keep their own feel)
##  - runs: look-ahead weighted to the side you're running across the screen; recentres behind a run on
##    jumps and (in player.gd) on rails only after you've left the view alone for a moment
##  - height: small hops and steps don't bob the view; long drops are followed tightly with a slight look down
##  - walls: pulls in smoothly (never inside the wall, never a one-frame pop) and waits a beat before easing out
##  - cost: the bot scan runs ~7 times a second; ray/shape queries and exclude lists are cached (no per-frame
##    allocations); phones cast one sight line a frame instead of two
## Feel pass 18 (`--no-feel18`, measured by `--feel-probe` camspots): while the view turns, the wide early-warning
## probe looks where the boom is turning to (about a quarter second ahead), and pulls in a little quicker, so
## swinging the view round into a wall or a stack eases in instead of jumping metres in one frame; and the
## pivot the boom hangs from (over the shoulder, plus look-ahead) is kept out of walls and low ceilings beside
## Vesk, so the lens can't end up inside a wall he is standing against (one probe cast a frame)

## rails31 (`--no-rails31-cam`): on a short, wide screen (a phone held sideways, 844x390) the opening shot
## had a dark girder across its top third and Vesk low behind the weapon card. Until Dodger is found (the
## first story zone, junk_crash) such screens get a higher camera looking down a little more, so Vesk sits
## higher in the frame and the girder leaves the top. Eases out once that zone is done. Desktop shapes
## (16:9, 16:10) are untouched.

const Device := preload("res://scripts/device.gd")
const R31 := preload("res://scripts/systems/rails31.gd")
var _r31_on := R31.on("cam")
var _r31_small := Device.phone() or Device.touch()
var r31_k := 0.0                 # 0..1 weight of the phone opening framing
const R31_PITCH := -0.2
const R31_BOOM := 0.9
const C24 := preload("res://scripts/combat24.gd")
## cam92 (`--no-cam92`, scripts/level/cam92/cam92.gd): small scenery (stalls, plants, lamp posts, low walls) never pushes the boom
## in and is hidden while it stands between the lens and Vesk; fights frame him with the bots around him a little more; and
## for a few seconds after a zone is cleared the view levels out and backs off to show the celebration instead of the sky
const C92 := preload("res://scripts/level/cam92/cam92.gd")
var _c92: RefCounted = null
var _lift187 := 0.0               # cam187 (`--no-cam187`): the pivot rises as the view pitches up, so the lens never sits on the floor under a flyer
var _c187 := not OS.get_cmdline_user_args().has("--no-cam187")
const C220 := preload("res://scripts/level/cam220/cam220.gd")
const W723 := preload("res://scripts/level/w723/w723.gd")
var _lift723 := 0.0
const F1040 := preload("res://scripts/level/f1040/f1040.gd")
var _aside1040 := Vector3.ZERO
const F1157 := preload("res://scripts/level/f1157/f1157.gd")
const T1173 = preload("res://scripts/level/t1173/t1173.gd")
var _late1157 := Vector3.ZERO      # f1157: what is left of a step the pivot took
var _shown1157 := Vector3.ZERO     # ... and how much of that the lens has room for
var _boom1173 := 0.0                # t1173: the boom of the last tick
var _cut1157 := 0.0
const O237 := preload("res://scripts/level/open237/open237.gd")   # open237: the pivot rises over the scrap pile's face behind Vesk
var _c188 := not OS.get_cmdline_user_args().has("--no-cam188")      # cam188: the boom stops short of the plaza fountain's bowl (level/cam188/lens_guard.gd)
## cam136 (`--no-cam136`, scripts/level/cam136/cam136.gd): in a boss fight the view keeps the boss in frame (soft look target, leaning pivot, wider boom and lens)
var _c136: RefCounted = preload("res://scripts/level/cam136/cam136.gd").new()
var _cele_t := 0.0                # seconds of the post-clear celebration framing left
var _cele_k := 0.0                # its weight (0..1)
var _thr_far := 0.0               # farthest weighted threat from Vesk (m), last scan
var _ex_b: Array[RID] = []
const C495 := preload("res://scripts/level/cam495/cam495.gd")   # cam495 (`--no-cam495`): tight places
const C496 := preload("res://scripts/level/cam496/cam496.gd")

var target: Node3D
var yaw := PI
var assist_free := 0.0           # combat24: > 0 after the stick pushed away from the assisted bot (no assist)
var pitch := -0.08
var shoulder := 0.6
var cam_y := 0.0
var fov_kick := 0.0
var shake := 0.0
var look_idle := 9.0
var mouse_sens := 0.0024
var pad_sens := 1.0
var invert_y := false
var invert_x := false             # settings (scripts/pc_settings.gd): mouse and stick turn the other way
var base_fov := 58.0              # settings: field of view
var user_boom := 0.0              # settings: camera distance (close -0.8 / normal 0 / far +1.1 m)
var aim_assist := true            # controller only: the view slows over a bot and leans onto it while firing
var assist_strength := 1.0        # settings: 0.5 low, 1 full (as tuned), 1.5 strong
var shake_t := 0.0                # runs the smooth shake noise
var lead := Vector3.ZERO          # the framing drifts a little ahead of a run so you see where you're going
var dip := 0.0                    # camera dips on hard landings
var recenter := not OS.get_cmdline_user_args().has("--no-cam-recenter")   # non-controller run recentering
var no_cam_moves := OS.get_cmdline_user_args().has("--no-cam-moves")   # no slide drop / rail-catch follow / flip hold
var slide_drop := 0.0
var kick := 0.0                   # weapon recoil (systems/weapon_feel.gd, already scaled by the shake setting): a quick pitch-up and nudge back
## extra framing a one-off moment eases in and out itself (the plaza reveal, level/junkyard/junk_opening.gd):
## degrees of field of view, metres of boom, radians of pitch and of yaw (the view only: steering still
## follows `yaw`) on top of the normal framing
var extra_fov := 0.0
var extra_yaw := 0.0
var extra_boom := 0.0
var extra_pitch := 0.0
var polish := not OS.get_cmdline_user_args().has("--no-camera-polish")   # the camera feel pass (header)

# --- polish state (all value types: nothing allocated per frame) ---
var _scan_t := 0.0
var _thr_w := 0.0                 # weighted threat count near Vesk (last scan)
var _thr_c := Vector3.ZERO        # weighted centre of those threats
var _thr_boss := false            # a boss is up: no yaw nudging, smaller pull-back
var _quiet_t := 0.0               # time since the last scan that found a threat
var _zoom := Vector2.ZERO         # (value, velocity) extra boom length for a crowd
var _fo := Vector3.ZERO           # framing offset toward the threats, and its velocity
var _fo_v := Vector3.ZERO
var _lead_v := Vector3.ZERO       # look-ahead spring velocity
var _tilt := Vector2.ZERO         # look-down on long drops (radians, velocity)
var _fall_from := 0.0             # height a fall started at (for "big drop" detection)
var _clear_t := 0.0               # boom: time the lens has been clear (eases out after a beat)
var _ex: Array[RID] = []          # boom: cached exclude list (refreshed when the target count changes)
var _ex_n := -1
var _ex_t := 0.0
var _rq := PhysicsRayQueryParameters3D.new()
var _sight := Vector2(-1.0, -1.0) # last hit distance per sight line (-1 = clear), for phones' alternate casts
var _sight_tot := Vector2.ZERO
var _sight_i := 0
var _lite := false
var _soft := SphereShape3D.new()
var _gr_t := 0
var _boom_v := 0.0
var _zoom_hold := 0.0
var _ground_y := -INF
var feel18 := not OS.get_cmdline_user_args().has("--no-feel18")
var _yaw_prev := NAN
var _yaw_rate := 0.0              # smoothed view turn speed (rad/s), for the turn-ahead wall probe

## cam57 (`--no-cam57`): gamepad look uses a round dead zone (0.18, rescaled) and a gentler curve (1.8 -> 1.6)
## with a slight speed-up when the stick is held fully over; aim assist keeps its bot a little longer and
## slows the view less (0.45 -> 0.40); recentring behind a run starts sooner; bigger crowds pull the boom back more.
var c57 := not OS.get_cmdline_user_args().has("--no-cam57")
const S270 := preload("res://scripts/level/stick270/stick270.gd")
const P495 := preload("res://scripts/level/pad495/pad495.gd")   # pad495: pad swing-in, wheel hold
const S380 := preload("res://scripts/level/swing380/swing380.gd")
var _pad_full := 0.0
var _assist_prev: Node3D = null

var pitch_node := Node3D.new()
var arm := SpringArm3D.new()
const S430 = preload("res://scripts/level/shake430/shake430.gd")
var camera := Camera3D.new()

func _ready() -> void:
	top_level = true
	add_child(pitch_node)
	pitch_node.add_child(arm)
	arm.add_child(camera)
	preload("res://scripts/level/post476/post476.gd").attach(self)   # post476: the drawn lens never inside a yard post
	arm.spring_length = 4.3
	arm.margin = 0.25
	# the arm itself never collides: update() casts for walls and eases the length (in fast, out slow),
	# so the camera doesn't snap in and out behind railings and posts
	arm.collision_mask = 0
	_probe.radius = 0.16
	_rq.collision_mask = 1
	_soft.radius = 1.1
	_lite = Device.phone()
	if C92.on():
		_c92 = C92.new()
		Game.zone_cleared.connect(func(_id): _cele_t = 12.0)
	Game.boss_started.connect(func(_n): _scan_t = 0.0)
	camera.fov = 58
	camera.current = true
	camera.far = 2500
	if target:
		global_position = target.global_position + Vector3(0, 1.55, 0)
		cam_y = target.global_position.y
		arm.add_excluded_object(target.get_rid())

func _unhandled_input(e: InputEvent) -> void:
	e = preload("res://scripts/level/mouse266/mouse266.gd").raw(e)   # mouse266: turn per mouse count, not per stretched pixel
	if e is InputEventMouseMotion and preload("res://scripts/level/mouse266/mouse266.gd").captured():   # mouse266: probe feeds counts headless
		yaw -= e.relative.x * mouse_sens * (-1.0 if invert_x else 1.0)
		pitch -= e.relative.y * mouse_sens * (-1.0 if invert_y else 1.0)
		if e.relative.length() > 0.5: look_idle = 0.0
	elif e is InputEventMouseButton and e.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func forward() -> Vector3:
	return Vector3(sin(yaw), 0, cos(yaw))

func aim_dir() -> Vector3:
	return -camera.global_transform.basis.z

func pivot() -> Vector3:
	return global_position

## Jump straight to the target (after a respawn or teleport) instead of sweeping across the level.
var _probe := SphereShape3D.new()
var _guard := SphereShape3D.new()
var _boom_len := 4.3
var _occl_t := 0.0
const OCCL_MIN := 2.0
var _boom_q := PhysicsShapeQueryParameters3D.new()
const O637 := preload("res://scripts/level/o637/o637.gd")   # o637: helpers that can do nothing this tick are not called
const P498 := preload("res://scripts/level/phys498/phys498.gd")   # phys498: the skip lists go to the engine only when they change
var _boom_qb := PhysicsShapeQueryParameters3D.new()     # phys498: the same cast with the plain list, and the wide one
var _boom_qs := PhysicsShapeQueryParameters3D.new()
## Camera distance after walls: pulls in at once when something is in the way, eases back out over
## about half a second once it clears.
func _boom(dt: float, want: float) -> float:
	if polish: return _boom_polish(dt, want)
	var from := pitch_node.global_position
	var dir := pitch_node.global_basis.z
	_boom_q.shape = _probe
	_boom_q.transform = Transform3D(Basis(), from)
	_boom_q.motion = dir * want
	_boom_q.collision_mask = 1
	# the player, bots and the boss never push the camera around (only the world does)
	var ex: Array[RID] = []
	if target: ex.append(target.get_rid())
	for b in get_tree().get_nodes_in_group("targets"):
		if b is CollisionObject3D: ex.append((b as CollisionObject3D).get_rid())
	_boom_q.exclude = ex
	var r := get_world_3d().direct_space_state.cast_motion(_boom_q)
	var free := want * (r[0] if r.size() > 0 else 1.0)
	free = maxf(free - 0.1, 0.3)
	# something thin (an upright, a railing) between where the lens wants to be and Vesk for more than
	# a moment: stay in front of it (checked at the wanted spot, so easing out never slides back behind it)
	var want_len := free
	if target:
		var at := from + dir * free
		# two sight lines (chest and head), so bars and lattices that one slips through still count
		var hit := {}
		for hy in [1.0, 1.6]:
			var eye: Vector3 = target.global_position + Vector3(0, hy, 0)
			var rq := PhysicsRayQueryParameters3D.create(eye, at); rq.collision_mask = 1; rq.exclude = ex
			var h := get_world_3d().direct_space_state.intersect_ray(rq)
			if h and (hit.is_empty() or eye.distance_to(h.position) > hit.d):
				hit = { d = eye.distance_to(h.position), total = eye.distance_to(at) }
		if not hit.is_empty():
			_occl_t += dt
			if _occl_t > 0.12:
				# never closer than OCCL_MIN for this: a partly hidden Vesk beats a lens in his ear
				want_len = maxf(free * hit.d / maxf(hit.total, 0.01) - 0.35, minf(OCCL_MIN, free))
		else:
			_occl_t = 0.0
	if free < _boom_len: _boom_len = free                                   # a wall: at once
	elif want_len < _boom_len: _boom_len = lerpf(_boom_len, want_len, 1.0 - exp(-9.0 * dt))
	else: _boom_len = lerpf(_boom_len, want_len, 1.0 - exp(-4.0 * dt))
	return _boom_len

## The polished boom: same casts, cached queries; pulls in smoothly but capped so the lens is never inside
## the wall (the probe already stops 0.26 short of the surface), and eases out only after a short clear beat.
func _boom_polish(dt: float, want: float) -> float:
	var from := pitch_node.global_position
	var dir := pitch_node.global_basis.z
	_refresh_ex(dt)
	if _c92: _ex = _c92.excl(dt, self, _ex_b)       # cam92: small scenery is left out of every cast below
	_ex = preload("res://scripts/level/chief423/chief423.gd").boom_ex(_ex)       # chief423: the Chief's deck legs don't pull the lens in (they hide)
	_ex = preload("res://scripts/level/cam444/cam444.gd").boom_ex(self, _ex, want)       # cam444: looking up in a fight, low deck pieces don't pull the lens in (they hide)
	if _yard: _ex = preload("res://scripts/level/cam467/cam467.gd").boom_ex(_ex)       # cam467: in the boss arena the scaffold stacks and back-wall boards don't pull the lens in (they hide)
	if _yard: _ex = C473.boom_ex(self, _ex)       # cam473: the Crane Bot's base and the magnet crates don't fold the boom (its upper body stays solid)
	if _yard: _ex = preload("res://scripts/level/post474/post474.gd").boom_ex(self, _ex)       # post474: the yard magnet posts don't fold the boom (it passes them; they hide)
	var rl: bool = not O637.ON or (target != null and target.get("riding") == true)      # o637: grind495 acts on a rail only
	if rl: _ex = preload("res://scripts/level/grind495/grind495.gd").boom_ex(_ex)       # grind495: on a rail, the railings it runs past don't fold the boom
	_ex = preload("res://scripts/level/rail498/rail498.gd").boom_ex(_ex)       # rail498: a railing the rail runs right past, the lens goes past it too
	_ex = preload("res://scripts/level/cam495/cam495_stalls.gd").boom_ex(self, _ex)       # cam495: in the Market Terrace fight the stalls, crates and rails don't pull the lens in (they hide)
	_boom_q.shape = _probe
	_boom_q.transform = Transform3D(Basis(), from)
	_boom_q.motion = dir * want
	_boom_q.collision_mask = 1
	P498.excl(_boom_q, _ex)
	var space := get_world_3d().direct_space_state
	var r := space.cast_motion(_boom_q)
	var free := want * (r[0] if r.size() > 0 else 1.0)
	# (feel18: backed right up to a wall the boom may shrink below 0.3 m: a lens in his ear, where the near
	# fade dithers him out, beats one inside the wall)
	free = maxf(free - 0.1, 0.05 if feel18 else 0.3)
	if _yard: free = C473.boom_free(self, from, dir, free)       # cam473: not into the boss's base or upper body
	if _yard: free = preload("res://scripts/level/post474/post474.gd").boom_free(self, from, dir, free)       # post474: never inside a post; a post it passes hides
	var want_len := free
	if _c92 and r.size() > 0:
		# cam92: small scenery (left out of `_ex`) still keeps the lens from sitting inside it, but only comes in as far as
		# 2.4 m, not to the wall-hugging distance a solid gets; it is hidden while it's in the way (cam92.gd fade)
		var rp := space.cast_motion(P498.twin(_boom_q, _boom_qb, _ex_b))
		if rp.size() > 0 and rp[0] < r[0] - 0.002:
			want_len = minf(want_len, maxf(want * rp[0] - 0.1, minf(2.4, free)))
	# a wider probe sees a post or a corner coming a beat early, so the lens is already in when the
	# hard probe touches it (no pop); it only eases, the hard probe still decides what's solid
	_boom_q.shape = _soft
	var turning := feel18 and absf(_yaw_rate) > 0.6
	if turning: _boom_q.motion = dir.rotated(Vector3.UP, clampf(_yaw_rate * 0.25, -0.9, 0.9)) * want
	var soft: Array[RID] = _ex
	if _c92:       # cam98: the wide probe ignores low kerbs too
		soft = preload("res://scripts/level/rail498/rail498.gd").boom_ex(_c92.soft_ex())
		if rl: soft = preload("res://scripts/level/grind495/grind495.gd").boom_ex(soft)
	var r2 := space.cast_motion(P498.twin(_boom_q, _boom_qs, soft))
	C496.near = r2.size() > 0 and r2[0] < 1.0       # t712
	if r2.size() > 0 and r2[0] < 1.0 and _c92: r2[0] = _c92.relax(self, _boom_q, want, want * r2[0]) / want   # cam98: a thin corner
	_boom_q.shape = _probe
	_boom_q.motion = dir * want
	if r2.size() > 0 and r2[0] < 1.0:
		want_len = minf(want_len, maxf(want * r2[0] + 0.1, minf(1.5, free)))
	if rl: want_len = preload("res://scripts/level/grind495/grind495.gd").boom_in(from, dir, want, want_len)       # grind495: on a rail, in ahead of a railing it crosses, no snap
	want_len = minf(want_len, C496.ahead(self, from, dir, want, dt))   # cam495 / cam496: a wall the turn is about to bring behind the lens
	if target:
		var at := from + dir * free
		P498.excl(_rq, _ex)
		# two sight lines (chest, head); phones cast one per frame and keep the other's last answer
		for i in 2:
			if _lite and i != _sight_i: continue
			var eye: Vector3 = target.global_position + Vector3(0, 1.0 if i == 0 else 1.6, 0)
			_rq.from = eye; _rq.to = at
			var h := space.intersect_ray(_rq)
			_sight[i] = eye.distance_to(h.position) if h else -1.0
			_sight_tot[i] = eye.distance_to(at)
		_sight_i = 1 - _sight_i
		var hd := maxf(_sight.x, _sight.y)
		if hd >= 0.0:
			var tot := _sight_tot.x if _sight.x >= _sight.y else _sight_tot.y
			_occl_t += dt
			if _occl_t > 0.12:
				# cam113: a wall right next to Vesk (hd < 2.2 m) with the lens held out at OCCL_MIN puts its face over the whole screen:
				# let the lens come in front of it (no closer than 0.7 m) instead
				want_len = maxf(free * hd / maxf(tot, 0.01) - 0.35, minf(C495.one_line(self, clampf(hd - 0.2, 0.7, OCCL_MIN), OCCL_MIN) if _c92 else OCCL_MIN, free))   # cam495: only when both lines are blocked
		else:
			_occl_t = 0.0
	if want_len < _boom_len - 0.05: _clear_t = 0.0
	else: _clear_t += dt
	var was := _boom_len
	var o495: Vector3 = C495.out(self, want_len)   # cam495: a folded boom comes back sooner
	if want_len < _boom_len:
		# in: critically damped (even the first frame is gentle); a sudden hard hit is capped so the lens
		# stops just short of what the probe touched (never inside), keeping the spring's speed continuous
		var bs := C496.come_in(self, want_len, 14.0 if turning else 9.0, dt)   # cam496: at the speed the coming wall needs
		_boom_len = bs.x; _boom_v = bs.y
	elif _clear_t > o495.x:
		# out: slower, after a short clear beat, and never past the target
		var bs2 := _spring(Vector2(_boom_len, _boom_v), want_len, o495.y, dt)
		_boom_len = minf(bs2.x, want_len); _boom_v = bs2.y if bs2.x < want_len else 0.0
		if _c92: _boom_len = minf(_boom_len, was + o495.z * dt)       # cam110: never a jump out, whatever the frame time
	else:
		_boom_v = 0.0
	# (feel18: the lens may run only a little past the probe's stop, not 0.2 m, which put it in the wall)
	var slack := 0.06 if feel18 else 0.2
	if _boom_len > free + slack:
		_boom_len = free + slack
		_boom_v = (_boom_len - was) / dt
		# feel18: a hard cap can hand the spring a huge inward speed that then overshoots the boom past
		# Vesk (negative length: the lens swings through to his front); keep the speed sane, never < 0.05 m
		if feel18: _boom_v = maxf(_boom_v, C495.hit_v(self))   # cam495: it stops there, not 0.2 m further in
	if feel18 and _boom_len < 0.05:
		_boom_len = 0.05; _boom_v = maxf(_boom_v, 0.0)
	if _c92:
		# cam110: last word, a hair-thin sweep of the final length against the walls (props are left out): never end a frame inside one
		_guard.radius = 0.03
		_boom_q.shape = _guard; _boom_q.motion = dir * _boom_len; P498.excl(_boom_q, _ex)
		var rg := space.cast_motion(_boom_q)
		_boom_q.shape = _probe
		if rg.size() > 0 and rg[0] < 1.0:
			_boom_len = maxf(_boom_len * rg[0] - 0.02, 0.05); _boom_v = minf(_boom_v, 0.0)
	return _boom_len

## feel18: the shoulder/look-ahead offset slides the pivot toward Vesk's head when it would sit in a wall
var _piv_q := PhysicsShapeQueryParameters3D.new()
func _safe_pivot(pos: Vector3, g: Vector3) -> Vector3:
	var from := Vector3(pos.x, minf(g.y, pos.y + 1.45), pos.z)
	var mv := g - from
	if mv.length() < 0.02 or _ex_n < 0: return g
	_piv_q.shape = _probe; _piv_q.collision_mask = 1; P498.excl(_piv_q, _ex)
	_piv_q.transform = Transform3D(Basis(), from); _piv_q.motion = mv
	var r := get_world_3d().direct_space_state.cast_motion(_piv_q)
	if r.size() == 0 or r[0] >= 1.0: return g
	return from + mv * r[0]

func _refresh_ex(dt: float) -> void:
	_ex_t -= dt
	var n := get_tree().get_node_count_in_group("targets")
	if n == _ex_n and _ex_t > 0.0: return
	_ex_n = n; _ex_t = 1.0
	_ex_b = []
	if target: _ex_b.append(target.get_rid())
	for b in get_tree().get_nodes_in_group("targets"):
		if b is CollisionObject3D: _ex_b.append((b as CollisionObject3D).get_rid())
	_ex = _ex_b

## critically damped spring on a scalar: s = (value, velocity)
static func _spring(s: Vector2, to: float, w: float, dt: float) -> Vector2:
	var x := s.x - to
	var e := exp(-w * dt)
	var tmp := (s.y + w * x) * dt
	return Vector2(to + (x + tmp) * e, (s.y - w * tmp) * e)

## Fights: every ~0.15 s, weigh the live bots near Vesk (closer = heavier) into a count and a centre.
func _scan_threats(pos: Vector3) -> void:
	_thr_w = 0.0; _thr_boss = false; _thr_far = 0.0
	var c := Vector3.ZERO
	if not camera.current: return
	for b in get_tree().get_nodes_in_group("bots"):
		if not (b is Node3D) or b.get("dead") or b.is_in_group("dead"): continue
		var bp: Vector3 = (b as Node3D).global_position
		var d := Vector2(bp.x - pos.x, bp.z - pos.z).length()
		if d > 17.0 or absf(bp.y - pos.y) > 9.0: continue
		var w := clampf(1.25 - d / 17.0, 0.25, 1.0)
		_thr_w += w; c += bp * w
		if d > _thr_far: _thr_far = d
	for b in get_tree().get_nodes_in_group("boss"):
		if not (b is Node3D) or b.get("dead") == true: continue
		var bp2: Vector3 = (b as Node3D).global_position
		if Vector2(bp2.x - pos.x, bp2.z - pos.z).length() > 45.0: continue
		_thr_boss = true
	if _thr_w > 0.0: _thr_c = c / _thr_w

func snap(p: Node3D) -> void:
	cam_y = p.global_position.y; _lift723 = 0.0; _aside1040 = Vector3.ZERO; _late1157 = Vector3.ZERO; _shown1157 = Vector3.ZERO; _cut1157 = 0.0
	var right := Vector3(-cos(yaw), 0, sin(yaw))
	global_position = p.global_position + Vector3(0, 1.55, 0) + right * -shoulder
	rotation = Vector3(0, yaw + PI + extra_yaw, 0)

## o637. `_calm`: he has not swung for half a second, longer than any of the swing helpers look back: they would hand back what they got
## and only note the framing, which is noted here and passed on when a swing starts. `_yard`: near the Crane Bot's yard (or just left it):
## only there the boss-arena helpers do anything.
var _calm := false
var _calm_v := [Vector3.ZERO, 0.0, 0.0]      # pivot offset, boom, pivot height of the last calm tick
var _calm_had := false
var _sw_f := -100000
var _yard := true
var _yard_n := 2
const C188 := preload("res://scripts/level/cam188/lens_guard.gd")
const C473 := preload("res://scripts/level/cam473/cam473.gd")
const YARD := Rect2(-30.0, -162.0, 60.0, 89.0)
func _gates(p) -> void:
	var f := Engine.get_physics_frames()
	if p.swing_hook != null: _sw_f = f
	_calm = O637.ON and p.swing_hook == null and f - _sw_f > Engine.physics_ticks_per_second / 2
	if not _calm and _calm_had:
		_calm_had = false
		if O637.CHECK and has_meta(&"s380_piv"): O637.note("swing start", maxf((_calm_v[0] as Vector3).distance_to(get_meta(&"s471_off")), maxf(absf(_calm_v[1] - get_meta(&"s380_boom")), absf(_calm_v[2] - get_meta(&"s380_piv")))))
		set_meta(&"s471_off", _calm_v[0]); set_meta(&"s471_pre", _calm_v[1]); set_meta(&"s380_boom", _calm_v[1]); set_meta(&"s380_piv", _calm_v[2])
	_yard_n = 2 if YARD.has_point(Vector2(p.global_position.x, p.global_position.z)) else maxi(_yard_n - 1, 0)
	_yard = not O637.ON or _yard_n > 0 or C473.LOG or C473._lift > 1e-4

func update(dt: float, p) -> void:
	_gates(p)
	# controller look, with a curve so small pushes aim precisely
	var lx := Input.get_axis("look_left", "look_right")
	var ly := Input.get_axis("look_up", "look_down")
	var curve := 1.8
	var ramp := 1.0
	if c57:
		var v := Vector2(Input.get_axis("look_left", "look_right"), Input.get_axis("look_up", "look_down"))
		var m := v.length()
		if m < 0.18: v = Vector2.ZERO
		else: v = v / m * clampf((m - 0.18) / 0.82, 0.0, 1.0)
		lx = v.x; ly = v.y; curve = 1.6
		_pad_full = _pad_full + dt if v.length() > 0.92 else maxf(0.0, _pad_full - dt * 3.0)
		ramp = 1.0 + 0.2 * smoothstep(0.25, 0.8, _pad_full)
	if S270.ON: var s270: Vector3 = P495.look(S270.look(dt), dt); lx = s270.x; ly = s270.y; curve = 1.0; ramp = s270.z   # stick270: one radial dead zone, curve on the push length
	var friction := 1.0
	var assist_bot: Node3D = null
	if preload("res://scripts/level/pad499/pad499.gd").aim(p) and aim_assist and assist_strength > 0.0:
		assist_bot = _assist_target(0.14 * (1.3 if assist_strength > 1.0 else 1.0), 60.0)
		if c57:
			# sticky: keep the last bot while it is still near the crosshair, so the pull doesn't flicker between two
			if is_instance_valid(_assist_prev) and not _assist_prev.get("dead") and _assist_prev != assist_bot and _assist_prev.has_method("center"):
				var tp: Vector3 = _assist_prev.center() - camera.global_position
				if aim_dir().angle_to(tp) < 0.17 and tp.length() < 60.0 and (assist_bot == null or aim_dir().angle_to(assist_bot.center() - camera.global_position) > 0.07):
					assist_bot = _assist_prev
			_assist_prev = assist_bot
		# combat24 (`--no-assist-break`): pushing the stick away from the bot lets go of it for 0.3 s (no slow-down,
		# no pull), so switching to the next bot isn't fought; across or onto it, the assist works as before
		if assist_bot and C24.assist_break:
			var tb: Vector3 = assist_bot.center() - camera.global_position
			if absf(lx) > 0.45 and -lx * angle_difference(yaw, atan2(tb.x, tb.z)) < 0.0: assist_free = 0.3
			assist_free -= dt
			if assist_free > 0.0: assist_bot = null
		if assist_bot: friction = 1.0 - (0.40 if c57 else 0.45) * assist_strength
	if absf(lx) + absf(ly) > (0.0 if S270.ON else 0.05):   # stick270: its dead zone already starts from zero
		look_idle = 0.0
		yaw -= signf(lx) * pow(absf(lx), curve) * 3.4 * ramp * pad_sens * dt * friction * (-1.0 if invert_x else 1.0)
		pitch -= signf(ly) * pow(absf(ly), curve) * 2.4 * pad_sens * dt * (-1.0 if invert_y else 1.0) * friction
	else:
		look_idle += dt
	# controller aim assist: while firing, ease the crosshair onto the bot nearest to it
	if assist_bot and p.aim_hold > 0.5:
		var to2: Vector3 = (assist_bot.center() - camera.global_position).normalized()
		var k := 1.0 - exp(-4.5 * assist_strength * dt)
		yaw += angle_difference(yaw, atan2(to2.x, to2.z)) * k
		pitch = lerpf(pitch, clampf(asin(clampf(to2.y, -1.0, 1.0)), -0.7, 0.55), k * 0.5)
	# while running with a controller and not steering the view, swing in behind the run
	var hv := Vector2(p.velocity.x, p.velocity.z)
	# (held off for a moment after a wall kick or rail hop, so a flip in direction does not whip the view round)
	if p.using_pad and (recenter or not P495.ON) and look_idle > (0.5 if c57 else 0.7) and p.aim_hold <= 0.0 and not p.riding and hv.length() > 3.0 and (p.cam_hold <= 0.0 or no_cam_moves):
		if P495.ON: yaw += P495.swing(angle_difference(yaw, atan2(hv.x, hv.y)), look_idle, hv.length(), dt)
		else: yaw += angle_difference(yaw, atan2(hv.x, hv.y)) * (1.0 - exp(-(1.2 if c57 else 0.9) * dt)) * minf(1.0, (hv.length() - 3.0) / 4.0)
	# mouse / keyboard / touch: once the view has been left alone for a moment, drift in behind a run
	# (gentler, and never swings round when he runs back toward the camera)
	elif recenter and not p.using_pad and look_idle > (1.2 if c57 else 1.4) and p.aim_hold <= 0.0 and not p.riding and p.grounded and hv.length() > 4.0:
		var dd := angle_difference(yaw, atan2(hv.x, hv.y))
		if absf(dd) < 2.0:
			yaw += dd * (1.0 - exp(-(0.7 if c57 else 0.55) * dt)) * minf(1.0, (look_idle - (1.2 if c57 else 1.4)) / 1.0) * minf(1.0, (hv.length() - 4.0) / 4.0)
	# polish: the same drift carries on through jumps (softer, and only when the jump already heads roughly
	# away from the lens, so it tidies a drifted view rather than swinging it)
	elif polish and recenter and not p.using_pad and look_idle > 1.4 and p.aim_hold <= 0.0 and not p.riding and not p.grounded and p.cam_hold <= 0.0 and hv.length() > 4.0:
		var da := angle_difference(yaw, atan2(hv.x, hv.y))
		if absf(da) < 1.0:
			yaw += da * (1.0 - exp(-0.35 * dt)) * minf(1.0, (look_idle - 1.4) / 1.0)
	if polish: _frame_fight(dt, p, hv)
	if polish: _c136.frame(dt, self, p, hv)
	if _c92: _cele_frame(dt, p)
	pitch = clampf(pitch, -0.7, 0.55)
	if not is_nan(_yaw_prev) and dt > 0.0:
		_yaw_rate = lerpf(_yaw_rate, angle_difference(_yaw_prev, yaw) / dt, 1.0 - exp(-12.0 * dt))
	_yaw_prev = yaw

	shoulder = lerpf(shoulder, 0.95 if p.aim_hold > 0.0 else 0.55, 1.0 - exp(-5.0 * dt))
	# follow the body as drawn: a rail catch snaps him sideways and eases the model over (vis_off); track that
	var pos: Vector3 = p.global_position + (Vector3(p.vis_off.x, 0, p.vis_off.z) if not no_cam_moves else Vector3.ZERO)
	var foot := pos.y
	if not (p.grounded or p.riding):
		foot = minf(maxf(cam_y, pos.y - 1.5), pos.y)
	var rate := 10.0 if (p.grounded or p.riding) else (12.0 if pos.y < cam_y else 3.0)
	if polish:
		var dy := foot - cam_y
		if p.grounded or p.riding:
			# steps, kerbs and little hop landings ease in; real height changes still catch up quickly
			# (slopes keep about the old lag: the gap there settles where the rate is near the old 10)
			rate = lerpf(3.5, 10.0, clampf((absf(dy) - 0.12) / 0.5, 0.0, 1.0)) if not p.riding else 10.0
			_fall_from = pos.y
		else:
			_fall_from = maxf(_fall_from, pos.y)
			if dy < 0.0 or p.velocity.y < -6.0:
				# falling below the take-off height: follow, and tighter the longer the drop gets
				var k := clampf((_fall_from - pos.y - 1.0) / 4.0, 0.0, 1.0)
				rate = lerpf(6.0, 14.0, k)
				# a long drop: lead the fall by its speed (cancels the follow lag) but never below the
				# ground he'll land on (one ray down every few frames, only while dropping)
				if k > 0.0 and p.velocity.y < -6.0:
					_gr_t -= 1
					if _gr_t <= 0:
						_gr_t = 4
						P498.excl(_rq, _ex)
						_rq.from = pos + Vector3(0, 0.3, 0); _rq.to = pos + Vector3(0, -60, 0)
						var h := get_world_3d().direct_space_state.intersect_ray(_rq)
						_ground_y = (h.position as Vector3).y if h else -INF
					foot = maxf(pos.y + p.velocity.y * 0.13 * k, maxf(_ground_y, pos.y - 4.0))
	if not O637.ON or not (p.grounded or p.riding): var c370: Vector2 = preload("res://scripts/level/climbcam370/climbcam370.gd").follow(self, p, pos, foot, rate, cam_y, _ex); foot = c370.x; rate = c370.y   # climbcam370: pivot clear of a top he climbs onto
	if not _calm: var c471: Vector2 = preload("res://scripts/level/swing471/swing471.gd").follow(self, p, pos, foot, rate); foot = c471.x; rate = c471.y   # swing471: through a swing the view follows his height both ways
	var d276: float = preload("res://scripts/level/ride276/ride276.gd").deck_dy(p, dt); cam_y += d276   # ride276: the height follow moves with the deck he stands on
	cam_y = lerpf(cam_y, foot, 1.0 - exp(-rate * dt))
	var right := Vector3(-cos(yaw), 0, sin(yaw))
	# lead: drift a little ahead of a run (not while aiming, grinding or swinging, which have their own framing)
	var lead_to := Vector3.ZERO
	if p.aim_hold <= 0.0 and hv.length() > 2.0:
		lead_to = Vector3(hv.x, 0, hv.y) * 0.05
		lead_to = lead_to.limit_length(0.7)
	if polish:
		lead_to = Vector3.ZERO
		if p.aim_hold <= 0.0 and hv.length() > 2.0:
			# look-ahead: more for running across the screen, less when running back at the lens
			var v3 := Vector3(hv.x, 0, hv.y)
			var f := forward()
			var along := v3.dot(f)
			var side := v3 - f * along
			lead_to = (f * along * (0.065 if along > 0.0 else 0.03) + side * 0.085).limit_length(1.15)
		# critically damped: no kink when the run turns or stops
		var e := exp(-3.0 * dt)
		var x := lead - lead_to
		var tmp := (_lead_v + x * 3.0) * dt
		lead = lead_to + (x + tmp) * e
		_lead_v = (_lead_v - tmp * 3.0) * e
	else:
		lead = lead.lerp(lead_to, 1.0 - exp(-2.5 * dt))
	dip = lerpf(dip, float(p.land_t) * 0.22, 1.0 - exp(-(30.0 if p.land_t > dip else 6.0) * dt))
	slide_drop = lerpf(slide_drop, (0.4 if p.sliding else 0.0) if not no_cam_moves else 0.0, 1.0 - exp(-8.0 * dt))
	if _c187:
		if C220.ON: _lift187 = lerpf(_lift187, C220.lift_to(pitch, arm.spring_length), 1.0 - exp(-C220.LIFT_RATE * dt))   # cam220: may rise higher
		else: _lift187 = lerpf(_lift187, clampf(sin(maxf(pitch, 0.0)) * arm.spring_length - 0.62, 0.0, 1.0), 1.0 - exp(-5.0 * dt))
		_lift187 = preload("res://scripts/level/cam444/cam444.gd").lift(self, _lift187, dt)   # cam444: looking up in a fight, the lens clears the floor without losing Vesk
	var l473: float = C473.lift(self, dt) if _yard else 0.0   # cam473: over the Crane Bot's base, not into it
	var tgt := Vector3(pos.x, cam_y + 1.55 - dip - slide_drop + _lift187 + O237.lift + l473, pos.z) + right * -shoulder + lead
	if polish: tgt += _fo + _c136.fo
	var v498: Vector2 = preload("res://scripts/level/rail498/rail498.gd").frame(self, p, dt); tgt += right * v498.x   # rail498: past a railing at the rail's side, lean to its open end
	if polish: tgt += C495.slide(self, pos, tgt, dt)   # cam495: off a wall the boom would graze
	if polish: tgt += C496.side(self, pos, tgt, dt)   # cam496: a wall right behind him: over the shoulder that has room
	var g := global_position + Vector3(0, d276 - _lift723, 0) - _aside1040 - _shown1157   # ride276; w723, f1040: without last tick's lift and slide
	g.x = lerpf(g.x, tgt.x, 1.0 - exp(-13.0 * dt))
	g.z = lerpf(g.z, tgt.z, 1.0 - exp(-13.0 * dt))
	g.y = lerpf(g.y, tgt.y, 1.0 - exp(-16.0 * dt))
	var raw1157 := g
	if polish and feel18: g = _safe_pivot(pos, g)
	g = preload("res://scripts/level/bosscam402/bosscam402.gd").pivot(self, pos, g)   # bosscam402: the lens never on Vesk's back (boss/fight leans)
	if O637.CHECK and _calm: O637.note("swing pivot", preload("res://scripts/level/swing471/swing471.gd").pivot(self, pos, g, dt).distance_to(g) + preload("res://scripts/level/swing471/swing471.gd").follow(self, p, pos, foot, rate).distance_to(Vector2(foot, rate)))
	if O637.CHECK and not _yard:
		O637.note("yard", 0.0 if C473.boom_ex(self, _ex) == _ex and preload("res://scripts/level/post474/post474.gd").boom_ex(self, _ex) == _ex and preload("res://scripts/level/cam467/cam467.gd").boom_ex(_ex) == _ex and C473.lift(self, dt) < 1e-3 else INF)
	if _calm: _calm_v[0] = Vector3(g.x - pos.x, 0, g.z - pos.z)
	else: g = preload("res://scripts/level/swing471/swing471.gd").pivot(self, pos, g, dt)   # swing471: mid-swing the pivot slides, never cut sideways in one frame
	g = C495.clear(self, pos, g)   # cam495: never right against a wall
	global_position = g
	var was1173 := _late1157
	if F1157.ON: _late1157 = F1157.late(_late1157, g - raw1157, _cut1157, not _calm and C495._swinging(self), dt); _cut1157 = (g - raw1157).length()
	rotation = Vector3(0, yaw + PI + extra_yaw, 0)
	if polish:
		# long drops: tilt a touch down to show where he'll land (not while aiming; off with shake off)
		var fall := _fall_from - pos.y
		var tilt_to := 0.0
		if not (p.grounded or p.riding) and p.velocity.y < -8.0 and fall > 2.5 and p.aim_hold <= 0.0 and Game.shake_scale > 0.0:
			tilt_to = -0.16 * clampf((fall - 2.5) / 4.0, 0.0, 1.0)
		_tilt = _spring(_tilt, tilt_to, 4.0, dt)
		if _r31_on: _r31_frame(dt)
		pitch_node.rotation = Vector3(pitch + _tilt.x + v498.y + extra_pitch + R31_PITCH * r31_k, 0, 0)
		arm.spring_length = _boom(dt, 4.3 - maxf(0.0, pitch) * 2.4 + _zoom.x + _c136.boom + extra_boom + user_boom + R31_BOOM * r31_k + 1.3 * _cele_k)
		if _c92 and target: _c92.fade(dt, self, target)
	else:
		if _r31_on: _r31_frame(dt)
		pitch_node.rotation = Vector3(pitch + extra_pitch + R31_PITCH * r31_k, 0, 0)
		arm.spring_length = _boom(dt, 4.3 - maxf(0.0, pitch) * 2.4 + extra_boom + user_boom + R31_BOOM * r31_k)
	if _c188 and (not O637.ON or (C188.ready and global_position.distance_squared_to(C188._c) < 900.0)): arm.spring_length = C188.limit(arm, arm.spring_length)   # cam188: not into the fountain
	arm.spring_length = preload("res://scripts/level/cam331/cam331.gd").limit(self, arm, arm.spring_length, dt)   # cam331: in front of a big bot, not through it
	if _c187 and C220.ON: arm.spring_length = C495.cap_ease(self, arm.spring_length, C220.boom_cap(pitch_node.rotation.x, arm.spring_length, _lift187), dt)   # cam220: lens off the floor under flyers
	if O637.CHECK and _calm:
		var o_len := arm.spring_length; var o_y := global_position.y
		O637.note("swing boom", absf(preload("res://scripts/level/swing471/swing471.gd").boom_out(self, S380.ease_boom(self, o_len, dt), dt) - o_len) + absf(global_position.y - o_y))
	if _calm: _calm_v[1] = arm.spring_length; _calm_v[2] = global_position.y; _calm_had = true
	else: arm.spring_length = S380.ease_boom(self, arm.spring_length, dt)   # swing380: mid-swing under a deck lip the boom eases in, no one-frame snap
	if not _calm: arm.spring_length = preload("res://scripts/level/swing471/swing471.gd").boom_out(self, arm.spring_length, dt)   # swing471: past the lip the boom comes back out
	if _c187: global_position.y = preload("res://scripts/level/cam285/cam285.gd").floor_y(self, cam_y, pitch_node.rotation.x, arm.spring_length, _ex)   # cam285: lens not under LENS_MIN while the eased lift catches up
	arm.spring_length = preload("res://scripts/level/body414/body414.gd").drop_ease(self, arm.spring_length, dt)   # body414: after a deck drop the boom comes back out at once
	if polish and W723.ON:       # w723: a squeezed lens goes up over his head, not into his chest
		_lift723 = W723.lift(self, p, p.velocity.y, arm.spring_length, _lift723, dt, _ex)
		global_position.y += _lift723
		_aside1040 = F1040.aside(self, p, p.velocity.y, arm.spring_length, _aside1040, dt, _ex)   # f1040: no room above, past his shoulder
		global_position += _aside1040
	if T1173.ON and F1157.ON:      # t1173: with the boom coming in as well the lens itself hardly jumps
		if _late1157 != Vector3.ZERO: _late1157 = T1173.trim(_late1157, F1157.step(_late1157, was1173, dt), arm.spring_length - _boom1173, pitch_node.global_basis.z)
		_boom1173 = arm.spring_length
	_shown1157 = F1157.late_free(self, arm.spring_length, _late1157, _ex) if _late1157 != Vector3.ZERO else Vector3.ZERO      # f1157: past a corner the pivot steps in at once, the view follows
	global_position += _shown1157
	var speed_fov := clampf((hv.length() - 9.0) / 8.0, 0.0, 1.0) * 8.0
	fov_kick = lerpf(fov_kick, speed_fov, 1.0 - exp(-4.0 * dt))
	camera.fov = base_fov + fov_kick + extra_fov + _c136.fov
	# shake: smooth layered noise scaled by trauma squared (a jolt that settles, not a random jitter)
	if shake > 0.0:
		shake_t += dt
		var tr := minf(shake, 1.5); tr = tr * tr
		var n := Vector3(sin(shake_t * 37.0) + sin(shake_t * 23.0 + 1.7) * 0.6, sin(shake_t * 31.0 + 0.6) + sin(shake_t * 19.0 + 2.9) * 0.6, 0)
		camera.position = n * tr * 0.06
		camera.rotation = Vector3(0, 0, (sin(shake_t * 27.0 + 4.1) + sin(shake_t * 13.0) * 0.5) * tr * 0.012)
		shake = maxf(0.0, shake - dt * 3.0)
		S430.rig_tick()
	else:
		camera.position = Vector3.ZERO; camera.rotation = Vector3.ZERO
	if kick > 0.001:
		camera.rotation.x += kick * 0.012
		camera.position.z += kick * 0.05
		kick = maxf(0.0, kick - dt * (6.0 + 8.0 * kick))

## cam92: for 12 s after a zone is cleared (and while no bot is about) a view left pointing up eases down to a level one
## and the boom backs off a little, so the confetti and the cheering crowd are in frame instead of the sky. Only while the
## view is left alone (stick / mouse movement hands it straight back), never while aiming or in a cutscene.
func _cele_frame(dt: float, p) -> void:
	var on_ := _cele_t > 0.0 and _thr_w <= 0.0 and not Game.input_locked
	_cele_t = maxf(0.0, _cele_t - dt)
	_cele_k = move_toward(_cele_k, 1.0 if on_ else 0.0, dt * (0.6 if on_ else 1.0))
	if on_ and look_idle > 0.5 and p.aim_hold <= 0.0 and not p.riding and pitch > -0.1:
		pitch = lerpf(pitch, -0.1, 1.0 - exp(-1.8 * dt))

## Fights: pull the boom back a little for a crowd and lean the framing toward the threats; after a fight
## hold a moment, then ease back. Only nudges the view's direction when it's been left alone, nobody's
## aiming, there's no boss and the threats sit off to one side (never swings round to behind).
func _frame_fight(dt: float, p, hv: Vector2) -> void:
	var pos: Vector3 = p.global_position
	_scan_t -= dt
	if _scan_t <= 0.0:
		_scan_t = 0.15
		_scan_threats(pos)
		_quiet_t = 0.0 if _thr_w > 0.0 else _quiet_t + 0.15
	var zoom_to := 0.0
	var fo_to := Vector3.ZERO
	if _thr_w > 0.0 or _quiet_t < 0.9:
		var n := _thr_w
		if n > 0.0: _zoom_hold = clampf((n - 1.0) * (0.6 if c57 else 0.5), 0.0, 1.0 if _thr_boss else (1.9 if c57 else 1.5))
		# cam92: and back off enough to keep the far ones in frame (a few metres past 9 m out)
		if _c92 and n > 0.0: zoom_to = _zoom_hold + clampf((_thr_far - 9.0) * 0.22, 0.0, 1.4)
		else: zoom_to = _zoom_hold   # (held through a short lull, so a wave dying and the next arriving don't pump)
		var to := _thr_c - pos; to.y = 0.0
		if to.length() > 0.5:
			fo_to = (to * 0.12).limit_length(1.1) if not _c92 else (to * 0.2).limit_length(2.0)   # cam92: lean further onto the bots
		# the nudge: slow, and fades in with how long the view's been left alone
		if not _thr_boss and n > 0.0 and look_idle > 2.0 and p.aim_hold <= 0.0 and p.cam_hold <= 0.0 and not p.riding and hv.length() < 6.0 and Game.shake_scale > 0.0:
			var dd := angle_difference(yaw, atan2(to.x, to.z))
			if absf(dd) > 0.55 and absf(dd) < 2.0:
				yaw += (dd - signf(dd) * 0.55) * (1.0 - exp(-0.3 * dt)) * minf(1.0, (look_idle - 2.0) / 1.5)
	_zoom = _spring(_zoom, zoom_to, 1.4 if zoom_to > _zoom.x else 0.9, dt)
	var w := 1.6 if fo_to.length() > _fo.length() else 1.0
	var e := exp(-w * dt)
	var x := _fo - fo_to
	var tmp := (_fo_v + x * w) * dt
	_fo = fo_to + (x + tmp) * e
	_fo_v = (_fo_v - tmp * w) * e

const T409 := preload("res://scripts/level/target409/target409.gd")
## The bot closest to the crosshair within `cone` radians (and in sight), for controller aim assist.
func _assist_target(cone: float, rng: float) -> Node3D:
	if T409.on(): return T409.pick(self, cone, rng)   # target409: the first bot in the cone both the lens and the gun can reach
	var from: Vector3 = camera.global_position
	var fwd := aim_dir()
	var best: Node3D = null
	var best_a := cone
	for b in get_tree().get_nodes_in_group("bots"):
		if not (b is Node3D) or b.get("dead") or not b.has_method("center"): continue
		var to: Vector3 = b.center() - from
		var dist := to.length()
		if dist > rng or dist < 1.5: continue
		var a := fwd.angle_to(to) * clampf(dist / 12.0, 0.6, 1.0)   # close bots are wide on screen: a bit more cone
		if a < best_a: best_a = a; best = b
	if best:
		var q := PhysicsRayQueryParameters3D.create(from, best.center()); q.collision_mask = 1
		if get_world_3d().direct_space_state.intersect_ray(q): return null
	return best

## rails31: the phone opening framing's weight (see the header)
func _r31_frame(dt: float) -> void:
	var want := 0.0
	var vs := get_viewport().get_visible_rect().size
	# wide and short: a phone or touch screen sideways, or any window under 600 px tall (not a 21:9 monitor)
	if vs.y > 0.0 and vs.x / vs.y >= 1.9 and (_r31_small or vs.y < 600.0) and Game.story and Game.story.has_method("current_id") and Game.story.current_id() == "junk_crash":
		want = 1.0
	r31_k = move_toward(r31_k, want, dt * (2.0 if want > r31_k else 0.7))
