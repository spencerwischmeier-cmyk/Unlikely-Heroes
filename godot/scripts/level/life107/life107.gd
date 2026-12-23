extends Node3D
## life107: the existing citizens move like people (priority 2: bring the world to life). Nobody new is added and no routing or
## pathing decision is touched; this is a motion and animation layer over the people crowd.gd (panic crowd, liberation
## citizens) and life43/48/70 (stall keepers, chatters, gardeners ...) already built.
##   walkers     start slow and speed up, ease off before they stop, slow down in tight turns, a little pace drift per person;
##               turns are rate-limited and eased (no snapping round); the clip speed follows the real ground speed with a
##               per-person stride, so feet do not skate; a short position smoothing takes the jitter out of crowd pushes;
##               they lean forward with speed, bank into turns and keep their head steady; a clip that starts is started at a
##               random point so a group never steps in lockstep.
##   standing    a slow weight shift and breathing, glances (at Vesk when he is near and in front, at a fight nearby, else
##               idle looking about), chatters nod while the other talks and now and then raise a hand to gesture.
##   Vesk passes people near him glance at him, walkers too (shorter).
## Mechanics: life107_mod.gd is a SkeletonModifier3D per near person (applied after the clip, five bones). Everything here only
## writes numbers onto it, onto the node's yaw / visual position and onto the AnimationPlayer's speed_scale.
## Phone-cheap: people past ~20 m (12 m on phones) keep only the yaw easing; the modifier is created when someone comes near
## and switched off again past that, with a cap on how many run at once; no allocation per frame (records are reused).
## Flags: --no-life107 (off), --life107-test (headless check, areas/zzzzzzzzzzz_life107.gd + life107_test.gd), --life107-debug.

const F887 := preload("res://scripts/level/f887/f887.gd")   # f887: people keep the right time on a slow PC
const Device := preload("res://scripts/device.gd")
const Mod := preload("res://scripts/level/life107/life107_mod.gd")
const C498 := preload("res://scripts/level/crowd498/crowd498.gd")   # crowd498: cheaper while off screen
const P193 := preload("res://scripts/level/perf193/perf193.gd")
## ground speed (m/s, for a person of scale 1) at which each walking clip plays at speed_scale 1 with no foot slide
const CL496 := preload("res://scripts/level/citlook496/citlook496.gd")   # citlook496: joins a walk on the right foot itself
const O620 := preload("res://scripts/level/o620/o620.gd")   # o620: hidden people far off
const REFS := {"run": 5.0, "run2": 4.8, "carry": 1.96, "sneak": 1.5}
const LOOPS := ["idle", "look", "run", "run2", "carry", "sneak"]
const MAXW_WALK := 6.5          # rad/s, fastest a walking person turns
const MAXW_IDLE := 4.0
const YAW_ACC := 38.0           # rad/s^2, how quickly a turn starts and ends

static func on() -> bool: return not OS.get_cmdline_user_args().has("--no-life107")

var debug := OS.get_cmdline_user_args().has("--life107-debug")
var rigs: Array = []
var crowd: Node
var scan_t := 0.5
var bot_t := 0.0
var bots: Array = []
var t := 0.0
var reach := Device.reach()
var mod_r := 20.0 * Device.reach()
var mod_max := Device.scale(28, 8)
var far_r := 46.0 * Device.reach()
var n_mod := 0
var stats := {rigs = 0, mods = 0, snaps = 0, maxw = 0.0, maxacc = 0.0}

func _ready() -> void:
	process_priority = 100          # after the crowd and the other owners have written this frame

# ------------------------------------------------------------------ the records
func _new_rig(n: Node3D, ap: AnimationPlayer, p, kind: String) -> Dictionary:
	var r := {n = n, ap = ap, p = p, kind = kind, sk = null, mod = null, mod_fail = false,
		sy = n.rotation.y, w = n.rotation.y, tgt = n.rotation.y, om = 0.0, f1 = randf_range(0.7, 1.4), ph = randf() * TAU,
		stride = randf_range(0.9, 1.12), vw = n.position, vt = n.position, vis = n.position, vv = Vector3.ZERO, v = 0.0, pv = 0.0,
		base = 0.0, sw = -1.0, age = 0.0, pstate = "", clip = "", moving = false,
		hy = 0.0, hp = 0.0, tilt = 0.0, gt = randf() * 2.0, gw = Vector3.ZERO, gv = false, gy = 0.0, gp = 0.0, gn = false,
		lean = 0.0, bank = 0.0, sway = 0.0, sw_a = 0.0, sw_t = randf_range(1.0, 4.0), sw_to = 0.0, sph = randf() * TAU, sf = randf_range(0.4, 0.8),
		nod_t = randf_range(2.0, 6.0), nod = 0.0, gest_t = randf_range(4.0, 12.0), gest = 0.0, gest_v = 0.0, chat = false, pace = 0.0, d = 999.0, snap = false, asleep = true, p193s = 0, pvx = 0.0, pvz = 0.0, gest_len = 2.0}
	r.chat = kind == "chat"
	return r

func _find_crowd() -> void:
	var lv := get_parent()
	if lv == null: return
	crowd = lv.get_node_or_null("Panic/Crowd")

func _scan() -> void:
	if crowd == null or not is_instance_valid(crowd): _find_crowd()
	if crowd != null and crowd.get("ready_") == true:
		for p in crowd.people:
			if p.has("r107") or p.ap == null: continue
			var r := _new_rig(p.node, p.ap, p, "crowd")
			p.r107 = true if preload("res://scripts/level/soak496/soak496.gd").ON else r   # soak496: the record points at the person; both ways round is never freed
			rigs.append(r)
	for n in get_tree().get_nodes_in_group("ambient_citizens"):
		if n.has_meta("l107") or not n is Node3D: continue
		var c: Dictionary = n.get_meta("c77", {})
		var kind := "stand"
		if String(c.get("src", "")) == "l48":
			var k := String(c.it.get("kind", ""))
			if k == "chat": kind = "chat"
		elif n.get_parent() != null and String(n.get_parent().name) == "Life_chat": kind = "chat"
		var r := _new_rig(n, c.get("ap"), null, kind)
		n.set_meta("l107", true)
		rigs.append(r)
	stats.rigs = rigs.size()

# ------------------------------------------------------------------ frame
func _process(dt: float) -> void:
	dt = F887.cap(dt)
	if dt <= 0.0: return
	t += dt
	scan_t -= dt
	if scan_t <= 0.0:
		scan_t = 1.5
		_scan()
	var pl: Node3D = Game.player
	if pl == null or not is_instance_valid(pl) or not pl.is_inside_tree(): return
	var pp := pl.global_position
	bot_t -= dt
	if bot_t <= 0.0:
		bot_t = 0.4
		bots.clear()
		for b in get_tree().get_nodes_in_group("bots"):
			if b is Node3D and b.is_inside_tree() and not b.is_in_group("dead") and b.get("dead") != true:
				bots.append((b as Node3D).global_position)
	n_mod = 0; _made615 = 0
	var o836: bool = O836.ON and P193.ON
	if o836:
		if _due.size() > rigs.size() or pp.distance_squared_to(_pp836) > 400.0: _due.clear()      # (he was put somewhere else)
		if _due.size() != rigs.size(): _due.resize(rigs.size()); _due_new = true      # (o1071)
		_pp836 = pp
	if O1071.ON and o836 and O620.ON and not O620.CHECK and not O836.CHECK: _loop71(dt, pp); return      # o1071
	for i in rigs.size():
		if o836 and t < _due[i]:      # o836: too far away to be in reach yet
			if O836.CHECK and is_instance_valid(rigs[i].n) and rigs[i].n.is_inside_tree(): V836.count("life107 person", Vector2(rigs[i].n.global_position.x - pp.x, rigs[i].n.global_position.z - pp.z).length() > far_r)
			continue
		var r: Dictionary = rigs[i]
		if O620.ON and r.p193s > 0 and P193.ON and not O620.CHECK:      # o620: asked first
			r.p193s -= 1; continue
		if not is_instance_valid(r.n):
			continue
		if P193.ON and r.get("p193s", 0) > 0:   # perf193: well out of range, look again in a few frames
			r.p193s -= 1
			if O620.CHECK and r.n.is_inside_tree() and r.n.visible: O620.count("life107 far", Vector2(r.n.global_position.x - pp.x, r.n.global_position.z - pp.z).length() > far_r)
			continue
		var n: Node3D = r.n
		if not n.is_inside_tree() or not n.visible:
			if O620.ON and P193.ON and n.is_inside_tree() and (r.p == null or r.p.state != "gone"):      # o620: hidden and far: as below
				var g2 := n.global_position
				if Vector2(g2.x - pp.x, g2.z - pp.z).length_squared() > (far_r + 12.0) * (far_r + 12.0):
					r.p193s = 4 + (Engine.get_process_frames() + int(n.get_instance_id())) % 4
					if o836: _wait(i, r, g2, pp)
			continue
		var rdt: float = preload("res://scripts/level/crowd506/crowd506.gd").after(r.p, dt) if r.p != null else dt     # crowd506: off screen every other frame
		if rdt < 0.0: continue
		var gp := n.global_position
		var dx := gp.x - pp.x; var dz := gp.z - pp.z
		var d2 := dx * dx + dz * dz
		r.d = d2
		if d2 > far_r * far_r or absf(gp.y - pp.y) > 25.0:
			_sleep(r)
			if P193.ON and d2 > (far_r + 12.0) * (far_r + 12.0):
				r.p193s = 4 + (Engine.get_process_frames() + int(n.get_instance_id())) % 4
				if o836: _wait(i, r, gp, pp)
			continue
		_step(r, rdt, pp, bots)
	_tidy()

## drop records of freed people now and then
func _tidy() -> void:
	if Engine.get_process_frames() % 300 == 0:
		var alive: Array = []
		for r in rigs:
			if is_instance_valid(r.n): alive.append(r)
		rigs = alive; _due.clear()
	stats.mods = n_mod

# ------------------------------------------------------------------ o1071: the same, for less (see o1071.gd). A change to _step, _yaw, _pose or _gaze belongs here too
const O1071 := preload("res://scripts/level/o1071/o1071.gd")
const C506 := preload("res://scripts/level/crowd506/crowd506.gd")
var _soon := PackedInt32Array()      # those of rigs that may be due before _soon_t
var _soon_t := -1.0
var _due_new := true
var _soon_of: Array = []             # rigs, as _soon was made from it (closeup392 puts another list in its place)
var _edt := -1.0                     # the frame time the easings below are for
var _e26 := 0.0; var _e14 := 0.0
var _pdt := -1.0
var _e7 := 0.0; var _e16 := 0.0; var _e65 := 0.0; var _e8 := 0.0

func _loop71(dt: float, pp: Vector3) -> void:
	if not is_same(_soon_of, rigs): _soon_of = rigs; _due.clear(); _due.resize(rigs.size()); _soon_t = -1.0
	if t >= _soon_t or _due_new:
		_due_new = false; _soon_t = t + O1071.SOON; _soon.clear()
		for i in _due.size(): if _due[i] < _soon_t: _soon.append(i)
	var far2 := far_r * far_r
	if O1071.CHECK:
		for i in rigs.size():
			if t < _due[i] and is_instance_valid(rigs[i].n) and rigs[i].n.is_inside_tree() and rigs[i].n.visible:
				var gap := far_r - Vector2(rigs[i].n.global_position.x - pp.x, rigs[i].n.global_position.z - pp.z).length()
				if gap > 0.0: O1071.note("m inside his reach and not looked at", gap)
	for i in _soon:
		if t < _due[i]: continue
		var r: Dictionary = rigs[i]
		if not is_instance_valid(r.n): continue
		var n: Node3D = r.n
		var p = r.p
		if not n.visible or not n.is_inside_tree():
			if n.is_inside_tree() and (p == null or p.state != "gone"):
				var g2 := n.global_position
				if Vector2(g2.x - pp.x, g2.z - pp.z).length_squared() > (far_r + 12.0) * (far_r + 12.0): _wait(i, r, g2, pp)
			continue
		var rdt := dt
		if p != null and C506.ON and p.has("dt506"):
			if p.rest506: continue
			rdt = F887.cap(p.dt506)
		var gp := n.global_position
		var dx := gp.x - pp.x; var dz := gp.z - pp.z
		var d2 := dx * dx + dz * dz
		r.d = d2
		if d2 > far2 or absf(gp.y - pp.y) > 25.0:
			if not r.asleep or (r.mod != null and r.mod.active): _sleep(r)
			if d2 > far2: _wait(i, r, gp, pp)      # (from the edge on: again after the shortest time he could take to get here)
			continue
		if not O1071.CHECK: _step71(r, n, p, rdt, pp)
		else: O1071.both(_step.bind(r, rdt, pp, bots), _step71.bind(r, n, p, rdt, pp), r, self)
	_tidy(); stats.mods = n_mod

func _step71(r: Dictionary, n: Node3D, p, dt: float, pp: Vector3) -> void:
	var near: bool = r.d < mod_r * mod_r and n_mod < mod_max
	if r.asleep:
		r.asleep = false; r.snap = true; stats.snaps += 1
		r.sy = n.rotation.y; r.tgt = r.sy; r.w = r.sy; r.om = 0.0
		r.vis = n.position; r.vt = n.position; r.vv = Vector3.ZERO; r.v = 0.0; r.pv = 0.0
		r.pvx = n.position.x; r.pvz = n.position.z; r.erase("still71")
	if dt != _edt: _edt = dt; _e26 = exp(-26.0 * dt); _e14 = 1.0 - exp(-14.0 * dt)
	if p != null:
		var cur_pos := n.position
		if not (r.has("still71") and cur_pos == r.vw):
			if not cur_pos.is_equal_approx(r.vw): r.vt = cur_pos
			var tgt: Vector3 = r.vt; var vis: Vector3 = r.vis
			var x := Vector3(vis.x - tgt.x, 0, vis.z - tgt.z)
			if x.length_squared() > 2.25 or absf(tgt.y - vis.y) > 1.0 or p.state == "gone":
				vis = tgt; r.vv = Vector3.ZERO; r.snap = true; stats.snaps += 1
			else:
				var vv: Vector3 = r.vv
				var tmp := (vv + 26.0 * x) * dt
				vv = (vv - 26.0 * tmp) * _e26
				vis = tgt + (x + tmp) * _e26
				vis.y = tgt.y
				r.vv = vv
			if cur_pos != vis: n.position = vis
			r.vis = vis
			r.vw = n.position
			var v0: float = r.v
			if not r.snap: r.v = lerpf(v0, Vector2(vis.x - r.pvx, vis.z - r.pvz).length() / dt, _e14)
			r.pvx = vis.x; r.pvz = vis.z
			r.pv = r.v
			r.moving = r.v > 0.35
			if r.v < 0.0001 and x.length_squared() < 1e-10 and (r.vv as Vector3).length_squared() < 1e-10: r.still71 = true
			else: r.erase("still71")
	# turning
	var cur := n.rotation.y
	if absf(angle_difference(cur, r.w)) > 0.0002: r.tgt = cur
	if r.om != 0.0 or r.sy != r.tgt or r.w != cur: _turn71(r, n, cur, dt)
	r.snap = false
	# clip
	var ap: AnimationPlayer = r.ap
	if ap != null:
		var cn: String = p.anim if p != null else ap.current_animation
		if cn != r.clip or not r.has("ref71"):
			if cn != r.clip:
				r.clip = cn
				if LOOPS.has(cn) and not (p != null and CL496.own_phase(p)) and ap.current_animation_length > 0.0: ap.seek(randf() * ap.current_animation_length, false)
			r.ref71 = float(REFS.get(cn, 0.0)) if p != null else 0.0
			r.pk71 = 1.0 if cn == "" or LOOPS.has(cn) or cn.begins_with("walk") else 0.0
		if r.ref71 > 0.0 and (p.state == "walk" or p.state == "board" or p.state == "queue"):
			ap.speed_scale = clampf(r.v / (r.ref71 * maxf(n.scale.x, 0.5) * r.stride), 0.12, 2.2)
	if p != null and (p.state == "walk" or r.pstate != p.state): _pace(r, p, dt)
	# the pose layer
	var m = r.mod
	if not near or (p.off if p != null else C498.off(n.global_position)):
		if m != null and m.active: m.active = false
		return
	if m == null:
		if r.mod_fail: return
		if F615.ON and _made615 >= 2: return
		_made615 += 1
		m = _make_mod(r)
		if m == null: return
	if not m.active: m.active = true
	n_mod += 1
	_pose71(r, m, n, dt, pp)

func _turn71(r: Dictionary, n: Node3D, cur: float, dt: float) -> void:
	var sy: float = r.sy; var om: float = r.om
	var err := angle_difference(sy, r.tgt)
	if r.snap and absf(err) > 1.2: sy = r.tgt; om = 0.0
	else:
		var mw := MAXW_WALK if r.moving else MAXW_IDLE
		om = move_toward(om, clampf(err * 9.0, -mw, mw), YAW_ACC * dt)
		var step := om * dt
		if absf(step) >= absf(err): step = err; om = 0.0
		sy = wrapf(sy + step, -PI, PI)
	r.sy = sy; r.om = om
	if cur != Vector3(0, sy, 0).y: n.rotation.y = sy; r.w = n.rotation.y
	else: r.w = cur

func _pose71(r: Dictionary, m, n: Node3D, dt: float, pp: Vector3) -> void:
	if dt != _pdt: _pdt = dt; _e7 = 1.0 - exp(-7.0 * dt); _e16 = 1.0 - exp(-1.6 * dt); _e65 = 1.0 - exp(-6.5 * dt); _e8 = 1.0 - exp(-8.0 * dt)
	var moving: bool = r.moving
	var v: float = r.v
	var lean: float = lerpf(r.lean, clampf(v / 5.0, 0.0, 1.2) * 0.1, _e7)
	var bank: float = lerpf(r.bank, clampf(-r.om * 0.012 * clampf(v / 3.0, 0.0, 1.0), -0.1, 0.1), _e7)
	r.lean = lean; r.bank = bank
	r.sw_t -= dt
	if r.sw_t <= 0.0:
		r.sw_t = randf_range(2.5, 7.0); r.sw_to = randf_range(-0.035, 0.035)
	var sway: float = lerpf(r.sw_a, 0.0 if moving else r.sw_to, _e16)
	r.sw_a = sway
	var breath := 0.0
	if not moving:
		sway += sin(t * r.sf * 1.7 + r.sph) * 0.008
		breath = sin(t * 1.5 + r.sph) * 0.006
	# gaze
	if r.gv or r.gt - dt <= 0.0: _gaze(r, dt, pp, bots, moving)
	else: r.gt -= dt
	var hy: float; var hp: float
	if r.gn: hy = lerpf(r.hy, r.gy, _e65); hp = lerpf(r.hp, r.gp, _e65)
	else: hy = lerpf(r.hy, 0.0, _e65); hp = lerpf(r.hp, 0.0, _e65)
	r.hy = hy; r.hp = hp
	var nod := 0.0
	if r.chat: nod = _chat71(r, dt, moving)
	elif r.gest != 0.0: r.gest = lerpf(r.gest, 0.0, _e8)
	var pk: float = r.pk71 if r.has("pk71") else 1.0
	m.lean = clampf(lean + breath, -0.1, 0.1) * pk
	m.bank = bank * pk
	m.sway = sway * pk
	m.gaze_yaw = hy * pk
	m.gaze_pitch = clampf(hp + nod, -0.2, 0.2) * pk
	m.tilt = sin(t * 0.37 + r.ph) * (0.009 if moving else 0.03) * pk
	m.gest = r.gest * pk
	m.twist = 0.0

## chatters: nod while the other talks, a hand now and then. Gives the nod
func _chat71(r: Dictionary, dt: float, moving: bool) -> float:
	var nod := 0.0; var gt := 0.0
	if not moving:
		r.nod_t -= dt
		if r.nod_t <= 0.0: r.nod_t = randf_range(3.0, 8.0); r.nod = 1.0
		if r.nod > 0.0:
			r.nod = maxf(r.nod - dt / 1.1, 0.0)
			nod = sin((1.0 - r.nod) * TAU * 2.0) * 0.12 * sin((1.0 - r.nod) * PI)
		r.gest_t -= dt
		if r.gest_t <= 0.0:
			var talking: bool = r.clip == "idle" or r.clip == "look"
			r.gest_t = randf_range(5.0, 12.0) if talking else 2.0
			r.gest_v = 1.0 if talking else 0.0
			r.gest_len = randf_range(1.4, 2.6)
		if r.gest_v > 0.0:
			r.gest_v -= dt / r.gest_len
			gt = minf(sin(clampf(1.0 - r.gest_v, 0.0, 1.0) * PI) * 2.5, 1.0) * (0.8 + 0.2 * sin(t * 7.0 + r.ph))
	r.gest = lerpf(r.gest, gt, _e8)
	return nod

const O836 := preload("res://scripts/level/o836/o836.gd")
const V836 := preload("res://scripts/level/o836/view836.gd")
var _due := PackedFloat64Array()      # o836: the time each of rigs is looked at again
var _pp836 := Vector3.INF
func _wait(i: int, r: Dictionary, at: Vector3, pp: Vector3) -> void:
	r.p193s = 0
	_due[i] = O836.again(t, Vector2(at.x - pp.x, at.z - pp.z).length() - far_r)

func _sleep(r: Dictionary) -> void:
	var m = r.mod
	if m != null and m.active: m.active = false
	r.asleep = true

func _step(r: Dictionary, dt: float, pp: Vector3, bot_list: Array) -> void:
	var n: Node3D = r.n
	var p = r.p
	var crowd_p: bool = p != null
	var near: bool = r.d < mod_r * mod_r and (n_mod < mod_max)
	if r.asleep:                       # back in range after being left alone: take what the owner has, no swing from an old value
		r.asleep = false; r.snap = true; stats.snaps += 1
		r.sy = n.rotation.y; r.tgt = r.sy; r.w = r.sy; r.om = 0.0
		r.vis = n.position; r.vt = n.position; r.vv = Vector3.ZERO; r.v = 0.0; r.pv = 0.0
		r.pvx = n.position.x; r.pvz = n.position.z
	# ---- what the owner wrote this frame (target), and whether it is a jump (respawn, queue shove)
	var cur_pos := n.position
	if crowd_p:
		if not cur_pos.is_equal_approx(r.vw): r.vt = cur_pos
		var tgt: Vector3 = r.vt
		var off := Vector3(tgt.x - r.vis.x, 0, tgt.z - r.vis.z)
		if off.length_squared() > 2.25 or absf(tgt.y - r.vis.y) > 1.0 or p.state == "gone":
			r.vis = tgt; r.vv = Vector3.ZERO; r.snap = true; stats.snaps += 1
		else:
			const W := 26.0
			var x: Vector3 = r.vis - tgt; x.y = 0.0
			var tmp: Vector3 = (r.vv + W * x) * dt
			r.vv = (r.vv - W * tmp) * exp(-W * dt)
			r.vis = tgt + (x + tmp) * exp(-W * dt)
			r.vis.y = tgt.y
		if not C498.ON or n.position != r.vis: n.position = r.vis
		r.vw = n.position
		# ground speed of what is shown: smoothed a little for the clip speed
		var pv := Vector3(r.vis.x - r.pvx, 0, r.vis.z - r.pvz).length() / dt
		r.pvx = r.vis.x; r.pvz = r.vis.z
		if r.snap: pv = r.v
		r.v = lerpf(r.v, pv, 1.0 - exp(-14.0 * dt))
		var acc := absf(r.v - r.pv) / dt
		if not r.snap and acc > stats.maxacc: stats.maxacc = acc
		r.pv = r.v
	r.moving = crowd_p and r.v > 0.35
	# ---- turning: eased and rate limited
	_yaw(r, dt)
	r.snap = false
	# ---- clip: random start phase; walking clips follow the ground speed
	var ap: AnimationPlayer = r.ap
	if ap != null:
		var cn: String = String(p.anim) if crowd_p else String(ap.current_animation)
		if cn != r.clip:
			r.clip = cn
			if LOOPS.has(cn) and not (crowd_p and CL496.own_phase(p)) and ap.current_animation_length > 0.0: ap.seek(randf() * ap.current_animation_length, false)
		if crowd_p and REFS.has(cn) and (p.state == "walk" or p.state == "board" or p.state == "queue"):
			var ref: float = REFS[cn] * maxf(n.scale.x, 0.5) * r.stride
			ap.speed_scale = clampf(r.v / ref, 0.12, 2.2)
	if crowd_p: _pace(r, p, dt)
	# ---- the pose layer (only for people near enough to be seen properly)
	var m = r.mod
	if not near or (p.off if crowd_p else C498.off(n.global_position)):       # crowd498: nobody sees it
		if m != null and m.active: m.active = false
		return
	if m == null:
		if r.mod_fail: return
		if F615.ON and _made615 >= 2: return          # first615: the crowd came to life in one frame; the rest follow in the next few
		_made615 += 1
		m = _make_mod(r)
		if m == null: return
	if not m.active: m.active = true
	n_mod += 1
	_pose(r, m, dt, pp, bot_list)

## the yaw the owner wrote is the aim; what is shown eases toward it at a limited turning rate
func _yaw(r: Dictionary, dt: float) -> void:
	var n: Node3D = r.n
	var cur := n.rotation.y
	if absf(angle_difference(cur, r.w)) > 0.0002: r.tgt = cur
	var err := angle_difference(r.sy, r.tgt)
	if r.snap and absf(err) > 1.2:
		r.sy = r.tgt; r.om = 0.0
	else:
		var mw := MAXW_WALK if r.moving else MAXW_IDLE
		var want := clampf(err * 9.0, -mw, mw)
		r.om = move_toward(r.om, want, YAW_ACC * dt)
		var step: float = r.om * dt
		if absf(step) >= absf(err): step = err; r.om = 0.0
		r.sy = wrapf(r.sy + step, -PI, PI)
		if absf(r.om) > stats.maxw: stats.maxw = absf(r.om)
	if not C498.ON or n.rotation.y != Vector3(0, r.sy, 0).y: n.rotation.y = r.sy
	r.w = n.rotation.y

## walkers: pace drift, slow starts and stops, and slower in a sharp turn. Writes crowd's p.speed (the owner's own value is kept in r.base).
func _pace(r: Dictionary, p: Dictionary, dt: float) -> void:
	var st: String = p.state
	if st != "walk":
		r.age = 0.0; r.pstate = st; r.sw = -1.0
		return
	if p.speed != r.sw: r.base = p.speed            # crowd (or liberation) gave this person a new speed
	r.pstate = st
	var travelling: bool = p.path.size() > 0 and not p.want_path
	if travelling: r.age += dt
	var fleeing: bool = p.flee_from != Vector3.ZERO
	var tin := 0.28 if fleeing else 0.75
	var f := lerpf(0.3, 1.0, smoothstep(0.0, 1.0, r.age / tin))
	if travelling and not fleeing:
		var last: Vector3 = p.path[p.path.size() - 1]
		var rem := Vector2(last.x - p.pos.x, last.z - p.pos.z).length()
		if rem < 2.4: f *= lerpf(0.45, 1.0, smoothstep(0.0, 2.4, rem))
	var terr := absf(angle_difference(r.sy, p.yaw))
	f *= 1.0 - 0.5 * clampf((terr - 0.4) / 1.1, 0.0, 1.0)
	f *= 1.0 + 0.07 * sin(t * 0.8 * r.f1 + r.ph)
	p.speed = r.base * f
	r.sw = p.speed

# ------------------------------------------------------------------ the pose layer
const F615 := preload("res://scripts/level/first615/first615.gd")
var _made615 := 0
func _make_mod(r: Dictionary):
	var n: Node3D = r.n
	var sks := n.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty(): r.mod_fail = true; return null
	var m: SkeletonModifier3D = Mod.new()
	(sks[0] as Skeleton3D).add_child(m)
	if not m.setup():
		r.mod_fail = true; m.queue_free(); return null
	m.name = "L107"
	r.mod = m
	return m

func _pose(r: Dictionary, m, dt: float, pp: Vector3, bot_list: Array) -> void:
	var n: Node3D = r.n
	var moving: bool = r.moving
	var v: float = r.v
	# lean forward with speed, bank into a turn
	var lean_t := clampf(v / 5.0, 0.0, 1.2) * 0.1
	var bank_t := clampf(-r.om * 0.012 * clampf(v / 3.0, 0.0, 1.0), -0.1, 0.1)
	var k := 1.0 - exp(-7.0 * dt)
	r.lean = lerpf(r.lean, lean_t, k); r.bank = lerpf(r.bank, bank_t, k)
	# weight shift while standing: a slow roll that now and then changes to the other leg, and breathing
	var still := not moving
	r.sw_t -= dt
	if r.sw_t <= 0.0:
		r.sw_t = randf_range(2.5, 7.0); r.sw_to = randf_range(-0.035, 0.035)
	r.sw_a = lerpf(r.sw_a, r.sw_to if still else 0.0, 1.0 - exp(-1.6 * dt))
	var sway: float = r.sw_a + sin(t * r.sf * 1.7 + r.sph) * 0.008 * (1.0 if still else 0.0)
	var breath := sin(t * 1.5 + r.sph) * 0.006 if still else 0.0
	# gaze
	_gaze(r, dt, pp, bot_list, moving)
	var gy: float = r.gy if r.gn else 0.0
	var gp: float = r.gp if r.gn else 0.0
	var kg := 1.0 - exp(-6.5 * dt)
	r.hy = lerpf(r.hy, gy, kg); r.hp = lerpf(r.hp, gp, kg)
	# chatters: nod while the other talks, a hand now and then
	var nod := 0.0
	var gt := 0.0
	if r.chat and still:
		r.nod_t -= dt
		if r.nod_t <= 0.0: r.nod_t = randf_range(3.0, 8.0); r.nod = 1.0
		if r.nod > 0.0:
			r.nod = maxf(r.nod - dt / 1.1, 0.0)
			nod = sin((1.0 - r.nod) * TAU * 2.0) * 0.12 * sin((1.0 - r.nod) * PI)
		r.gest_t -= dt
		if r.gest_t <= 0.0:
			var talking: bool = r.clip == "idle" or r.clip == "look"
			r.gest_t = randf_range(5.0, 12.0) if talking else 2.0
			r.gest_v = 1.0 if talking else 0.0
			r.gest_len = randf_range(1.4, 2.6)
		if r.gest_v > 0.0:
			r.gest_v -= dt / r.gest_len
			var e := sin(clampf(1.0 - r.gest_v, 0.0, 1.0) * PI)
			gt = minf(e * 2.5, 1.0) * (0.8 + 0.2 * sin(t * 7.0 + r.ph))
	r.gest = lerpf(r.gest, gt, 1.0 - exp(-8.0 * dt))
	# look111: only clips that are an upright stand or stride take the layer. Cowering, waving and other posed clips already
	# bend the body (a cowering chatter at a table looked folded over with a nod on top), so they get none of it.
	var pose_ok: bool = r.clip == "" or LOOPS.has(String(r.clip)) or String(r.clip).begins_with("walk")
	var pk := 1.0 if pose_ok else 0.0
	m.lean = clampf(r.lean + breath, -0.1, 0.1) * pk
	m.bank = r.bank * pk
	m.sway = sway * pk
	m.gaze_yaw = r.hy * pk
	m.gaze_pitch = clampf(r.hp + nod, -0.2, 0.2) * pk
	m.tilt = sin(t * 0.37 + r.ph) * 0.03 * (1.0 if still else 0.3) * pk
	m.gest = r.gest * pk
	m.twist = 0.0

## where the head points: Vesk when he is near and in front, a fight, else a slow look about. r.gy / r.gp are angles in the body's frame
func _gaze(r: Dictionary, dt: float, pp: Vector3, bot_list: Array, moving: bool) -> void:
	var n: Node3D = r.n
	r.gt -= dt
	var head := n.global_position + Vector3(0, 1.35 * n.scale.y, 0)
	if r.gt <= 0.0:
		var vd := Vector2(pp.x - head.x, pp.z - head.z).length()
		var picked := false
		var near_v: float = 5.5 if moving else 8.5
		if vd < near_v and absf(pp.y - head.y) < 3.0 and randf() < (0.55 if moving else 0.8):
			r.gw = pp + Vector3(0, 1.2, 0); r.gv = true; picked = true
			r.gt = randf_range(0.8, 1.8) if moving else randf_range(1.6, 3.6)
		if not picked and not moving:
			var best := 20.0 * 20.0; var bp := Vector3.ZERO
			for b in bot_list:
				var q: Vector3 = b
				var dd := (q.x - head.x) * (q.x - head.x) + (q.z - head.z) * (q.z - head.z)
				if dd < best: best = dd; bp = q
			if bp != Vector3.ZERO and randf() < 0.65:
				r.gw = bp + Vector3(0, 1.0, 0); r.gv = true; picked = true; r.gt = randf_range(1.2, 2.6)
		if not picked:
			r.gv = false
			if randf() < 0.45 and not moving:       # a look about: to one side, a little up or down
				r.gy = randf_range(-0.8, 0.8); r.gp = randf_range(-0.12, 0.18); r.gn = true
				r.gt = randf_range(1.0, 2.4)
			else:
				r.gn = false; r.gt = randf_range(1.5, 4.5)
	if r.gv:
		var loc: Vector3 = n.global_transform.basis.inverse() * (r.gw - head)
		var h := Vector2(loc.x, loc.z).length()
		var yaw := atan2(loc.x, loc.z)
		if absf(yaw) > 1.9:              # behind him: look straight ahead
			r.gn = false
		else:
			r.gy = clampf(yaw, -1.1, 1.1)
			r.gp = clampf(atan2(-loc.y, maxf(h, 0.2)), -0.35, 0.4)
			r.gn = true
