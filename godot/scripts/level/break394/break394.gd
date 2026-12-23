extends Node
## break394 (`--no-break394` = off): things that look breakable break, and break believably (level 1).
##
## Measured first (`--break394-probe`: every small prop on the route shot, swung at, dashed through, run into and landed
## next to; report /mnt/project-files/manager/break394/report.md):
##   LOOK-ALIKES  two systems put green bottles on the same stalls: react73's bottles pop (shards, clink), but react44 /
##                react71's litter bottles only tumbled away whole when shot, swung at or dashed through. The market and
##                the docks have both kinds a few metres apart, so the same bottle broke in one place and not the next.
##   MATERIAL     react73's pop played one answer for everything breakable: a grey smoke puff, plain cubes, and for the
##                flowerpot a wooden crate crack (crate_break + debris) with no soil or leaves from the bush in it; the
##                bottle used a metal panel pop. Glass doesn't smoke and terracotta doesn't crack like a plank.
##   REGROW       a broken pot came back after 30 s once Vesk was 12 m away, but react73 gave up waiting for the camera to
##                look away at 120 s (and after 90 s Vesk could be anywhere): a pot could grow back in plain view. react44's
##                knocked litter had the same 120 s give-up for its pop-home.
##   FIGHTS       a pop's smoke puff is a 0.6-0.7 m grey cloud: in a fight it sat over a bot or its tell.
## So:
##   bottles  a react44 / react71 bottle that is shot, swung at or dashed through breaks like react73's (a landing's
##            shake or a plain run still only knock it over); it grows back home the same way, out of view only.
##   answers  per material, from existing effects and sounds: glass = green shards + two glass clinks, no smoke;
##            terracotta = clay shards, soil dust, leaves from the bush, stone chip + leaf rustle; pumpkin = its own
##            soft thud and pop (unchanged). In a fight there is no smoke or dust (shards and sound only).
##   regrow   nothing grows back (or pops home) while it is on screen or Vesk is within 12 m, however long that takes.
## Hooks: react73._pop() (1 line). Everything else runs here after the prop systems and props211 (priority 130).
const R274 := preload("res://scripts/level/rest274/rest274.gd")
const AE := preload("res://scripts/systems/ambient_emitters.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-break394")
const FAR := 12.0
static var RESPAWN := 30.0
const GLASS := Color(0.4, 0.78, 0.55)
const TERRA := Color(0.78, 0.4, 0.26)
const SOIL := Color(0.42, 0.32, 0.22)
static var stats := { breaks = 0, glass = 0, terra = 0, pumpkin = 0, bottle44 = 0, regrow = 0, held_seen = 0, held_near = 0,
	fight = 0, fight_cover = 0, fight_hit_bot = 0 }
static var log_on := OS.get_cmdline_user_args().has("--break394-log")
static var me: Node = null

var L: Node
var broken: Array = []          # react44 / react71 bottles that broke: { R, it, t }
var _shock := {}                # system -> its shock count last frame
var _bump0 := 0
var _mh_prev := 0.0
var _swung := false
var _air_vy := 0.0             # the last airborne fall speed (react44's landing shake comes the frame he lands)
var _gt := 0
var _hold_t := 0.0
var _since := 0.0
var _hits := {}                # system name -> its hit count last frame
var _bn := {}                  # system name -> its item count when _bl was built
var _bl := {}                  # system name -> its bottles
var _frames_seen := 0
var _sys: Array = []           # [React44, React71] nodes, React73, Props211 (found once)

func _ready() -> void:
	L = get_parent()
	me = self
	process_priority = 130          # after React44 / 71 / 73 (0) and props211 (120)
	if log_on: get_tree().root.tree_exiting.connect(func(): print("[break394] ", stats))

static func in_fight() -> bool:
	var fr: Node = Game.main.get_node_or_null("FightReward") if Game.main else null
	return fr != null and fr.get("in_fight") == true

# ---------------------------------------------------------------- react73's pop (hooked from react73._pop)
## false = react73 plays its own (break394 off)
static func pop(R: Node, it: Dictionary, dir: Vector3) -> bool:
	if not ON:
		if log_on:      # paired logging with the fix off: count the breaks react73 plays itself
			stats.breaks += 1
			if in_fight(): stats.fight += 1; _fight_check((it.node as Node3D).global_position + Vector3(0, 0.25, 0))
		return false
	it.state = 1; it.t = 0.0; it.cd = 0.5
	var n: Node3D = it.node
	n.visible = false
	R.stats.pops += 1
	var p: Vector3 = n.global_position + Vector3(0, 0.25, 0)
	preload("res://scripts/level/l917/l917.gd").ping(p, 0)     # l917: people beside it jump or look
	answer(R, String(it.sub), p, dir, it.col)
	R._wake(it)
	return true

## the break itself, by material
static func answer(R: Node, sub: String, p: Vector3, dir: Vector3, col: Color) -> void:
	var fight := in_fight()
	stats.breaks += 1
	if fight: stats.fight += 1; _fight_check(p)
	match sub:
		"bottle":
			stats.glass += 1
			R._burst("shard", p, dir, GLASS)
			AE.play3("mk_lantern_clink", p, -8.0, 1.75, 0.12, 0.05)
			AE.play3("mk_lantern_clink", p, -11.0, 1.3, 0.1, 0.05)
		"pot":
			stats.terra += 1
			R._burst("shard", p, dir, TERRA)
			R._burst("leaf", p + Vector3(0, 0.12, 0), dir, Color.WHITE)
			if not fight: FX.puff(p - Vector3(0, 0.12, 0), SOIL.lerp(Color(0.8, 0.74, 0.64), 0.65))
			AE.play3("impact_stone", p, -11.0, 1.35, 0.1, 0.05)
			AE.play3("os_leaves", p, -14.0, 1.25, 0.1, 0.05)
		"pumpkin":
			stats.pumpkin += 1
			if not fight: FX.puff(p, col.lerp(Color(0.9, 0.88, 0.8), 0.6))
			R._burst("shard", p, dir, col)
			AE.play3("s50_crate_thud", p, -10.0, 0.7, 0.1, 0.1)
			AE.play3("patch_bubble_pop_1", p, -9.0, 0.8, 0.1, 0.1)
		_:
			if not fight: FX.puff(p, col.lerp(Color(0.9, 0.88, 0.8), 0.6))
			R._burst("shard", p, dir, col)
			AE.play3("crate_break", p, -13.0, 1.5, 0.1, 0.1)

## logger: a break in a fight next to a bot on screen (what its smoke used to cover)
static func _fight_check(p: Vector3) -> void:
	if not log_on: return
	var tree := Engine.get_main_loop() as SceneTree
	var cam := tree.root.get_viewport().get_camera_3d()
	if cam == null: return
	for b in tree.get_nodes_in_group("bots"):
		if not (b is Node3D) or not (b as Node3D).is_visible_in_tree(): continue
		var bp := (b as Node3D).global_position + Vector3(0, 0.8, 0)
		if not cam.is_position_in_frustum(bp): continue
		if bp.distance_to(p) < 2.0: stats.fight_hit_bot += 1
		var c := cam.global_position
		var ab := bp - c
		var k := clampf((p - c).dot(ab) / ab.length_squared(), 0.0, 1.0)
		if k > 0.05 and k < 0.98 and (c + ab * k).distance_to(p) < 0.8: stats.fight_cover += 1

# ---------------------------------------------------------------- per frame
func _process(dt: float) -> void:
	if not ON: return
	var t0 := Time.get_ticks_usec() if log_on else 0
	_tick(dt)
	if log_on:
		var us := Time.get_ticks_usec() - t0
		stats["us"] = int(stats.get("us", 0)) + us; stats["frames"] = int(stats.get("frames", 0)) + 1
		stats["max_us"] = maxi(int(stats.get("max_us", 0)), us)
		if us > 1000: stats["over_1ms"] = int(stats.get("over_1ms", 0)) + 1; stats["us_over_1ms"] = int(stats.get("us_over_1ms", 0)) + us

func _tick(dt: float) -> void:
	var pl = Game.player
	if pl == null or not is_instance_valid(pl): return
	var pp: Vector3 = pl.global_position
	if not bool(pl.grounded): _air_vy = float(pl.velocity.y)
	elif _gt > 2: _air_vy = 0.0
	_gt = 0 if not bool(pl.grounded) else _gt + 1
	var mh: float = float(pl.get("melee_hit")) if pl.get("melee_hit") != null else 0.0
	_swung = _mh_prev > 0.0 and mh <= 0.0
	_mh_prev = mh
	if _sys.is_empty() or (_frames_seen < 600 and _frames_seen % 60 == 0):
		_sys = [L.get_node_or_null("React44"), L.get_node_or_null("React71"), L.get_node_or_null("React73"), L.get_node_or_null("Props211")]
	_frames_seen += 1
	var p211: Node = _sys[3]
	if p211 != null and not is_instance_valid(p211): p211 = null
	var bump: int = int((p211.stats as Dictionary).get("bump", 0)) if p211 != null else 0
	var bumped := bump != _bump0
	_bump0 = bump
	for k in 2:
		var R: Node = _sys[k]
		if R == null or not is_instance_valid(R): continue
		var nm := String(R.name)
		var sh: int = int((R.stats as Dictionary).get("shock", 0))
		var shook: bool = sh != int(_shock.get(nm, sh))
		_shock[nm] = sh
		_bottles(R, pl, pp, shook, bumped)
		if _hold_t <= 0.0: _hold44(R, pp)
	_hold_t -= dt
	_since += dt
	if _hold_t <= 0.0:      # the view checks (camera frustum per waiting prop) every 0.15 s
		_hold_t = 0.15
		var R73: Node = _sys[2]
		if R73 != null and is_instance_valid(R73): _hold73(R73, pp)
		_regrow(pp, _since)
		_since = 0.0

## a bottle kicked this frame by a shot, the wrench or a dash breaks (a landing's shake, a plain run: it tips over)
func _bottles(R: Node, pl, pp: Vector3, shook: bool, bumped: bool) -> void:
	var hs := Vector2(pl.velocity.x, pl.velocity.z).length()
	var dashing: bool = float(pl.dash_t) > 0.0 or bool(pl.get("sliding")) or float(pl.since_dash) < 0.12
	var hits: Array = []
	# only when the system knocked something this frame (kick() counts hits; its t is 0, or one step if it moved since)
	var nh: int = int((R.stats as Dictionary).get("hits", 0))
	if nh == int(_hits.get(R.name, nh)): _hits[R.name] = nh; return
	_hits[R.name] = nh
	var nb: int = (R.items as Array).size()
	if int(_bn.get(R.name, -1)) != nb:       # the system's bottles, refreshed when its list changes (a break, a regrow, calm172)
		_bn[R.name] = nb
		_bl[R.name] = (R.items as Array).filter(func(x): return x.kind == "knock" and String(x.get("sub", "")) == "bottle")
	var fresh := get_process_delta_time() * 1.05 + 0.0005
	for it in _bl[R.name]:
		if int(it.state) != 1 or float(it.t) > fresh: continue
		if not is_instance_valid(it.node): continue
		var n: Node3D = it.node
		var near_pl := Vector2(n.global_position.x - pp.x, n.global_position.z - pp.z).length() < 2.0
		var by_dash := dashing and hs > 5.0 and near_pl
		var by_land := false
		if shook:
			# react73's landing rule for its bottles: a hard drop (> 13 m/s) close by breaks, a lighter one tips it over
			var imp := clampf(-_air_vy / 22.0, 0.3, 1.0)
			var dd := Vector2(n.global_position.x - pp.x, n.global_position.z - pp.z).length()
			by_land = imp > 0.6 and dd < 0.45 * (3.0 + 5.0 * imp)
		if not by_dash and not _swung and not by_land:
			if shook or (bumped and near_pl): continue
			if near_pl and hs > 6.0: continue          # react44's own run brush
		var v: Vector3 = it.v
		var dir := Vector3(v.x, 0, v.z).normalized() if Vector2(v.x, v.z).length() > 0.1 else Vector3(sin(pl.face_yaw), 0, cos(pl.face_yaw))
		hits.append([it, dir])
	for h in hits: _break44(R, h[0], h[1])

func _break44(R: Node, it: Dictionary, dir: Vector3) -> void:
	var n: Node3D = it.node
	var p := n.global_position + Vector3(0, 0.1, 0)
	for arr in ["items", "near", "active", "resting"]:
		var a_ = R.get(arr)
		if a_ is Array: (a_ as Array).erase(it)
	n.visible = false
	n.global_position = it.home; n.quaternion = it.home_q
	it.state = 0; it.v = Vector3.ZERO
	stats.bottle44 += 1
	var R73: Node = L.get_node_or_null("React73")
	if R73 != null: answer(R73, "bottle", p, dir, GLASS)
	broken.append({ R = R, it = it, t = 0.0 })

## waiting things never come back on screen or under Vesk's nose: react73's pots / bottles / pumpkins
func _hold73(R: Node, pp: Vector3) -> void:
	var lim: float = minf(float(R.respawn_after) * 0.9, float(R.respawn_after) - 0.4)     # checked every 0.15 s
	for it in R.active:
		if it.kind != "pot" or int(it.state) != 1 or float(it.t) < lim: continue
		var h: Vector3 = it.home
		if Vector2(h.x - pp.x, h.z - pp.z).length() < FAR: it.t = lim; stats.held_near += 1
		elif R274.seen(h) or R274.seen(h + Vector3(0, 0.3, 0)): it.t = lim; stats.held_seen += 1

## react44's knocked litter pops home after 120 s even in view: keep it waiting while it is seen
func _hold44(R: Node, pp: Vector3) -> void:
	for it in R.resting:
		if float(it.t) < 115.0 or not is_instance_valid(it.node): continue
		if R274.seen(it.home) or R274.seen((it.node as Node3D).global_position): it.t = 115.0

func _regrow(pp: Vector3, dt: float) -> void:
	if broken.is_empty(): return
	var i := broken.size() - 1
	while i >= 0:
		var b: Dictionary = broken[i]
		b.t += dt
		var it: Dictionary = b.it
		var R: Node = b.R if is_instance_valid(b.R) else null
		if R == null or not is_instance_valid(it.node):
			broken.remove_at(i); i -= 1; continue
		var h: Vector3 = it.home
		if b.t > RESPAWN and Vector2(h.x - pp.x, h.z - pp.z).length() > FAR and not R274.seen(h) and not R274.seen(h + Vector3(0, 0.3, 0)):
			broken.remove_at(i)
			(R.items as Array).append(it)
			(it.node as Node3D).visible = true
			R.send_home(it)
			stats.regrow += 1
		i -= 1

## probe / tests: everything back home now
func restore_all() -> void:
	for b in broken:
		var it: Dictionary = b.it
		if not is_instance_valid(it.node): continue
		(b.R.items as Array).append(it)
		var n: Node3D = it.node
		n.visible = true; n.scale = Vector3.ONE; n.global_position = it.home; n.quaternion = it.home_q
		it.state = 0
	broken.clear()
