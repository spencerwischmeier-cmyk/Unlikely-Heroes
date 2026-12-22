extends Node
## botmove355 (2026-12-13): enemies move smoothly and with weight. `--no-botmove355` turns all of it off.
## One node; after every bot's own physics tick (and enemy122's mesh layer) it fixes only what is DRAWN, on the models
## the bots already have: speeds, hitboxes, timings, damage and AI decisions are untouched (difficulty stays put).
##   Rolling   balls (Scrap / Plated Roller, Work-Crew Roller, Crew Chief) turn by the ground they really cover (drawn
##             position, so no spin against a wall or while knocked about) and by their real radius (the Chief's ball
##             and the bigger paint variants spun at a 0.5 m ball's rate)
##   Heading   a Scrap / Plated Roller's head follows a smoothed travel direction at a heavier capped rate: the
##             separation / detour nudges every 0.2 s no longer swing it to and fro, a reversal is a turn, not a flip
##   Crew      (helpers called from enemy_crew_roller.gd) a crew roller faces its travel with hysteresis (0.8 / 1.3 m/s, it
##             flipped between travel and its target around 1 m/s) and doesn't turn to grumble at a crewmate while
##             it rolls
##   Hornet    a Tin Hornet's body turns toward Vesk at most 300 deg/s (it could flip round 100+ degrees in 0.2 s)
##   Hover     a Tin Hornet's hover body leans into its own sideways travel (it leaned by the WORLD x speed, so against
##             its travel whenever it faced any other way than north)
##   Squash    the "pop" squash of a landing / hop / shot / chatter eases in over ~50 ms instead of one frame
## Logger: `--botmove355-log=<dir>/<tag>` (botmove355_log.gd).

const Foes21 := preload("res://scripts/chars/foes21.gd")
static var off := OS.get_cmdline_user_args().has("--no-botmove355")
const E495 := preload("res://scripts/level/eanim495/eanim495.gd")
const HEAD_RATE := 330.0      # deg/s, Scrap / Plated Roller head (was 520)
const HEAD_EASE := 9.0
const DIR_TAU := 0.12         # s, smoothing of the travel direction the head follows
const POP_IN := 0.05          # s, squash ease-in
const HORNET_RATE := 300.0    # deg/s, Tin Hornet body turn (anim108 capped it at 9 rad/s = 515)

const O696 := preload("res://scripts/level/o696/o696.gd")
var st := {}                  # bot instance id -> per-bot state

func _ready() -> void:
	process_physics_priority = 1000      # after the bots (0) and their enemy122 child layer
	process_mode = Node.PROCESS_MODE_PAUSABLE

## crew roller: does it face where it rolls? (hysteresis instead of a hard 1 m/s switch)
static func crew_travel(b: Node, sp: float) -> bool:
	if off: return sp > 1.0
	var on: bool = b.get_meta(&"b355_tr", false)
	on = sp > (0.8 if on else 1.3)
	b.set_meta(&"b355_tr", on)
	return on

## crew roller: may it turn to grumble at a crewmate? (not while it rolls along)
static func crew_chat(sp: float) -> bool:
	return off or sp < 0.8

func _physics_process(dt: float) -> void:
	if dt <= 0.0: return
	var seen := {}
	for b in get_tree().get_nodes_in_group("bots"):
		if not is_instance_valid(b) or b.get("dead") == true or not b.is_inside_tree(): continue
		var id: int = b.get_instance_id()
		seen[id] = true
		var s: Dictionary = st.get(id, {})
		if s.is_empty():
			s = _init_bot(b)
			st[id] = s
		var paused: bool = (Game.input_locked or b.player == null) if s.enemy and O696.ON else b.has_method("paused") and b.call("paused")
		if O696.ON:      # o696: only the layers this kind of bot has, no ball out of the picture, no squash at rest
			if not paused:
				if s.bb != null and not (s.roll_free and O696.hidden((b as Node3D).global_position)): _ball(b, s, dt)
				if s.roller: _head(b, s, dt)
				if s.flier:
					_turn(b, s, dt)
					_hover(b, s)
			if not s.enemy or s.pe != 0.0 or b.pop != 0.0 or b.pop_drawn != 0.0: _squash(b, s, dt)
		else:
			if not paused:
				_ball(b, s, dt)
				_head(b, s, dt)
				_turn(b, s, dt)
				_hover(b, s)
			_squash(b, s, dt)
		s.p = (b as Node3D).global_position
	if st.size() > seen.size():
		for id in st.keys(): if not seen.has(id): st.erase(id)

func _init_bot(b: Node) -> Dictionary:
	var s := { p = (b as Node3D).global_position, bm = null, bb = null, yaw = 0.0, dir = Vector3.ZERO, pe = 0.0, roller = false,
		enemy = b.get("pop_drawn") != null, flier = b.get("flier") == true, roll_free = b.get("ball") != null and float(b.get("react_mass")) < 2.0 }
	var ball = b.get("ball")
	if ball is Node3D:
		s.bm = ball_mesh(ball)
		s.bb = (ball as Node3D).basis
	var cap = b.get("cap")
	s.roller = cap is Node3D and String(b.call("kind")) == "roller"
	if s.roller: s.yaw = (cap as Node3D).rotation.y
	return s

## the ball's drawn radius (its mesh, in the bot's frame: model scale and variant size included)
## (read every tick: a bot's model scale can change after it spawns, the Crew Chief's grows as it drops in)
static func ball_mesh(ball: Node3D) -> MeshInstance3D:
	var mis: Array = [ball] if ball is MeshInstance3D else ball.find_children("*", "MeshInstance3D", true, false)
	for mi in mis:
		if (mi as MeshInstance3D).get_aabb().size.x > 0.0: return mi
	return null
static func ball_radius(mi: MeshInstance3D) -> float:
	if mi == null or not is_instance_valid(mi): return 0.5
	var ab: AABB = mi.get_aabb()
	return maxf(ab.size.x, ab.size.z) * 0.5 * mi.global_basis.get_scale().x

func _ball(b: Node, s: Dictionary, dt: float) -> void:
	var ball = b.get("ball")
	if not (ball is Node3D) or s.bb == null: return
	var bn := ball as Node3D
	var mv: Vector3 = (b as Node3D).global_position - (s.p as Vector3)
	mv.y = 0.0
	var d := mv.length()
	var basis: Basis = s.bb
	var on_floor := (b as CharacterBody3D).is_on_floor() if b is CharacterBody3D else true
	var r := ball_radius(s.bm)
	if d > 0.0005 and d < 1.0 and on_floor and r > 0.05:
		# the ball's parent may be turned (and scaled): roll it about the world axis, written in the parent's frame
		var axis_w := Vector3(mv.z, 0, -mv.x) / d
		var pb: Basis = (bn.get_parent() as Node3D).global_basis.orthonormalized() if bn.get_parent() is Node3D else Basis.IDENTITY
		var axis_l := (pb.inverse() * axis_w).normalized()
		basis = Basis(axis_l, d / r) * basis
	basis = basis.orthonormalized()
	bn.basis = Basis(basis.get_rotation_quaternion()).scaled(bn.basis.get_scale())
	s.bb = basis

func _head(b: Node, s: Dictionary, dt: float) -> void:
	if not s.roller or not Foes21.turn: return
	var cap := b.get("cap") as Node3D
	if cap == null or String(b.get("state")) != "chase" or float(b.get("daze")) > 0.0:   # (dazed: its own spin)
		s.yaw = cap.rotation.y if cap else 0.0; return
	var v: Vector3 = (b as CharacterBody3D).velocity if b is CharacterBody3D else Vector3.ZERO
	v.y = 0.0
	var dir: Vector3 = s.dir
	if v.length() > 0.05:
		dir = dir.lerp(v.normalized(), 1.0 - exp(-dt / DIR_TAU)) if dir.length() > 0.01 else v.normalized()
		s.dir = dir
	var tgt: float = s.yaw
	var pl = b.get("player")
	if (float(b.get("stun")) > 0.0 or float(b.get("backoff")) > 0.0) and pl is Node3D:
		var tp: Vector3 = (pl as Node3D).global_position - (b as Node3D).global_position
		tgt = atan2(tp.x, tp.z)
	elif not is_nan(E495.look_yaw(b)): tgt = E495.look_yaw(b)     # eanim495: looking round, or noticing Vesk
	elif dir.length() > 0.2: tgt = atan2(dir.x, dir.z)
	s.yaw = Foes21.turn_toward(float(s.yaw), tgt, HEAD_EASE, deg_to_rad(HEAD_RATE), dt)   # (no target: holds its heading)
	cap.rotation.y = s.yaw

## Tin Hornet: its body turns to keep Vesk in view; at most HORNET_RATE, so a dash under it is a quick turn, not a flip
## (its shots aim from its position, not its facing)
func _turn(b: Node, s: Dictionary, dt: float) -> void:
	if b.get("flier") != true or String(b.call("kind")) != "hornet": return
	var cq: Quaternion = (b as Node3D).global_basis.get_rotation_quaternion()
	var hq = s.get("hq")
	if hq is Quaternion:
		var ang: float = (hq as Quaternion).angle_to(cq)
		var mx := deg_to_rad(HORNET_RATE) * dt
		if ang > mx:
			cq = (hq as Quaternion).slerp(cq, mx / ang)
			(b as Node3D).global_basis = Basis(cq)
	s.hq = cq

func _hover(b: Node, s: Dictionary) -> void:
	if b.get("flier") != true: return
	var inner = b.get("inner")
	if not (inner is Node3D): return
	var v: Vector3 = b.get("velocity") if b.get("velocity") is Vector3 else Vector3.ZERO
	var vl: Vector3 = (b as Node3D).global_basis.orthonormalized().inverse() * v
	# the hornet wrote clampf(-velocity.x * 0.05) (world x): swap that term for its own sideways speed
	(inner as Node3D).rotation.z += clampf(-vl.x * 0.05, -0.5, 0.5) - clampf(-v.x * 0.05, -0.5, 0.5)

func _squash(b: Node, s: Dictionary, dt: float) -> void:
	var model = b.get("model")
	if not (model is Node3D): return
	var pop: float = float(b.get("pop")) if b.get("pop") != null else 0.0
	# eanim495: a landing or hop sets `pop` after the scale was drawn; dividing by it then shrank the bot 18% for one tick
	if E495.ON and b.get("pop_drawn") != null: pop = float(b.get("pop_drawn"))
	var pe: float = s.pe
	pe = minf(pop, pe + dt / POP_IN) if pop > pe else pop
	s.pe = pe
	if absf(pe - pop) < 0.0001: return
	# tick_common scaled the model by the raw pop: rescale by eased / raw, keeping enemy122's own squash on top
	var raw := Vector3(1.0 + pop * 0.28, 1.0 - pop * 0.18, 1.0 + pop * 0.28)
	var eased := Vector3(1.0 + pe * 0.28, 1.0 - pe * 0.18, 1.0 + pe * 0.28)
	(model as Node3D).scale *= eased / raw
