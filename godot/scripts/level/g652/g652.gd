extends Node
## g652 (`--no-g652` = off, PC only): the townsfolk's feet hold still on the ground and their hands hold what they use.
## Measured first with g652_probe.gd (`--g652-probe=<tsv>`), over the life43 / life48 spots and the people round them: a foot
## that was down still moved 4-15 cm a second in idle, look and wave and 23-39 in carry, and stood up to 16 cm under the floor
## in carry and sneak; the sweepers glided along with the broom head in the air half a metre from their hands; the plaza's bun
## seller had his hands in his cart three samples out of five.
##   CLIPS   idle, look, wave, shout, hop, carry and cower are re-baked with planted feet (tools/bake_stand.gd ->
##           models/citizens/gaits/g652_*.res). citlook496.gd gives them out: nothing per frame.
##   SWAY    life107's weight shift rolled the whole body, feet too: the legs take it back out (life107_mod.gd)
##   STEPS   someone standing who is turned round or shuffled along takes small steps instead of swivelling on their soles
##           (g652_mod.gd: near the camera only, and only while it happens; at most CAP people)
##   TOOLS   the sweepers' brooms reach the floor and both hands are on the shaft; the angler has both hands on his rod
##   ROOM    the bun sellers stand clear of their cart and step up to it to work; people using a counter or the
##           fountain stand 13 cm further off, out of their own hands' reach
## Nobody's place, path, clip choice or timing changes, apart from those few centimetres. Flags for tests: `--g652-log`.
const Device := preload("res://scripts/device.gd")
const PATH := "res://models/citizens/gaits/g652_%s.res"
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g652") and preload("res://scripts/level/citlook496/citlook496.gd").ON and ResourceLoader.exists(PATH % "cit_frog")
## g703 (`--no-g703` = off): people who stop walking step out of their stride instead of skating into their stance; steps are
## taken out to FAR; a sweeper's lane ends short of what stands at either end of it.
static var G703: bool = ON and not OS.get_cmdline_user_args().has("--no-g703")
const Mod := preload("res://scripts/level/g652/g652_mod.gd")
const C498 := preload("res://scripts/level/crowd498/crowd498.gd")
const STAND := ["idle", "look", "wave", "shout", "carry"]
const NEAR := 15.0
const CAP := 6
const FAR := 26.0               # g703: past NEAR only while fewer than FAR_CAP are stepping
const FAR_CAP := 4
const CAP7 := 8
const TURN := 0.35              # rad/s
const V := Vector2(0.03, 0.8)   # m/s: slower is standing, faster is walking (their walk clips do that)

static var _ankle := {}         # species -> [left, right]

## citlook496._lib: a species' clips, just gathered
static func clips(species: String, gait: String, lib: AnimationLibrary, offs: Dictionary) -> void:
	if not ON or gait == "k" or not ResourceLoader.exists(PATH % species): return
	var src: AnimationLibrary = load(PATH % species)
	_ankle[species] = src.get_meta("ankle")
	for n in src.get_animation_list():
		if lib.has_animation(n): lib.remove_animation(n)
		lib.add_animation(n, src.get_animation(n))
		offs.erase(n)                                  # (carry stands on the floor by itself now)

# ------------------------------------------------------------------ tools
## where the shoulders are, and how long the arm to the palm (metres, person scale 1)
const BODY := {frog = [1.03, 0.52], bird = [1.24, 0.53], mole = [0.90, 0.44], goat = [1.16, 0.52]}

## a sweeper (life.gd _b_sweep): `piv` turns about the hands, the broom hangs from it down to the floor
static func broom(p: Dictionary, piv: Node3D, br: Node3D) -> void:
	if not ON or p.ap == null: return
	var b: Array = BODY.get(p.sp, BODY.frog); var arm: float = b[1]
	var up := Vector3(0, b[0] - 0.02, 0.50 * arm); var lo := Vector3(0, b[0] - 0.50 * arm, 0.68 * arm)
	var d := (up - lo).normalized()
	var head := lo - d * ((lo.y - 0.05) / d.y)
	piv.position = (up + lo) * 0.5
	br.position = head - piv.position
	br.rotation.x = -atan2(-d.z, d.y)
	var k := (head.distance_to(up) + 0.1) / 1.45                 # its length follows the person
	br.scale = Vector3(1.0, k, 1.0)
	_hold(p, [_mark(br, Vector3(0, head.distance_to(lo) / k, 0)), _mark(br, Vector3(0, head.distance_to(up) / k, 0))])

## g703: how far a sweeper can go each way along his lane [lo, hi], with the broom ahead of him clear of what is there
static func lane(root: Node3D, half: float) -> Vector2:
	var out := Vector2(-half, half)
	if not G703: return out
	var sp := root.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.new()
	for s: float in [-1.0, 1.0]:
		for y: float in [0.3, 0.9]:
			for z: float in [-0.4, 0.0, 0.4]:
				q.from = root.to_global(Vector3(0, y, z)); q.to = root.to_global(Vector3(s * (half + 1.2), y, z))
				var h := sp.intersect_ray(q)
				if h.is_empty(): continue
				var far := maxf(q.from.distance_to(h.position) - 1.2, 0.3)
				if s < 0.0: out.x = maxf(out.x, -far)
				else: out.y = minf(out.y, far)
	return out

## the angler (life.gd _b_fisher)
static func rod(p: Dictionary, piv: Node3D) -> void:
	if not ON or p.ap == null: return
	(piv.get_child(0) as Node3D).rotation.y = PI       # (it pointed behind him, away from its own line)
	var b: Array = BODY.get(p.sp, BODY.goat); var arm: float = b[1]
	piv.position = Vector3(0.03, b[0] - 0.80 * arm, 0.50 * arm)
	_hold(p, [_mark(piv, Vector3(0, 0, 0.30)), _mark(piv, Vector3(0, 0, 0.06))])

static func _mark(on: Node3D, at: Vector3) -> Node3D:
	var m := Node3D.new(); on.add_child(m); m.position = at
	return m

static func _hold(p: Dictionary, marks: Array) -> void:
	p.node.set_meta("g652", true)
	var m := _mod(p.node, p.ap, String(p.sp))
	if m != null: m.marks = marks; m.active = true

static func _mod(n: Node3D, ap: AnimationPlayer, sp: String) -> SkeletonModifier3D:
	if n.has_meta("g652m"): return n.get_meta("g652m")
	var sks := n.find_children("*", "Skeleton3D", true, false)
	if sks.is_empty(): return null
	var m: SkeletonModifier3D = Mod.new(); m.name = "G652"; m.active = false
	m.set_meta("own_fade", true)                      # anim349 leaves its strength alone
	m.who = n; m.ap = ap
	m.ankle = _ankle.get(sp if sp.begins_with("cit_") else "cit_" + sp, [0.1, 0.1])
	(sks[0] as Skeleton3D).add_child(m)
	if not m.setup(): m.queue_free(); return null
	n.set_meta("g652m", m)
	return m

# ------------------------------------------------------------------ who takes steps
var l107: Node
var extra: Array = []           # sweepers: life107 has no record of them
var near: Array = []            # the records worth a look, gathered twice a second
var scan_t := 0.0
var scan_n := 0
var busy := 0
var fr := 0
var log_on := OS.get_cmdline_user_args().has("--g652-log")
var _us := 0; var _fr := 0; var _st := 0

func _ready() -> void:
	load("res://scripts/level/g710/g710.gd").reset()      # another level's stalls
	process_priority = 125      # everyone has been placed and turned this frame; before anim349

func _process(dt: float) -> void:
	if dt <= 0.0: return
	var t0 := Time.get_ticks_usec() if log_on else 0
	_run(dt)
	if log_on:
		_us += Time.get_ticks_usec() - t0; _fr += 1; _st += busy
		if _fr >= 600:
			print("[g652] director %.1f us a frame, pose %.1f us a frame, %.2f people stepping, %d steps" % [float(_us) / _fr, float(Mod.us) / _fr, float(_st) / _fr, Mod.steps])
			for r in extra: if is_instance_valid(r.n) and r.n.is_visible_in_tree(): print("[g652] sweeper at %s, steps %s, %.1f m from the camera, clip %s" % [r.n.global_position.snapped(Vector3(.1, .1, .1)), r.get("g652on", false), r.n.global_position.distance_to(get_viewport().get_camera_3d().global_position), r.ap.current_animation])
			_us = 0; _fr = 0; _st = 0; Mod.us = 0; Mod.steps = 0

func _run(dt: float) -> void:
	if l107 == null or not is_instance_valid(l107):
		l107 = get_parent().get_node_or_null("Life107")
		if l107 == null: return
	scan_t -= dt
	if scan_t <= 0.0:
		scan_t = 0.5
		if l107.get("crowd") != null: load("res://scripts/level/g710/g710.gd").check(l107.crowd)
		var was := near; near = []
		for r in l107.rigs:
			if r.d < (700.0 if G703 else 400.0) and is_instance_valid(r.n): near.append(r); r.g652n = scan_n
		for r in was:
			if r.get("g652n", -1) != scan_n and is_instance_valid(r.n) and r.n.has_meta("g652m") and r.n.get_meta("g652m") != null: r.n.get_meta("g652m").stop()
		scan_n += 1
		extra.clear()
		var l43 := get_parent().get_node_or_null("Life43")
		if l43 != null:
			for g in l43.groups:
				if g.root != null and String(g.d.k) == "sweep" and g.p.has("who"): extra.append({n = g.p.who.node, ap = g.p.who.ap, sp = g.p.who.sp})
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var cp := cam.global_position
	busy = 0; fr += 1
	for r in near:
		if not is_instance_valid(r.n) or r.asleep: continue
		r.g652t = float(r.get("g652t", 0.0)) + dt
		var i: int = r.n.get_instance_id() >> 1        # someone standing quietly is looked at every other frame (far off: every fourth)
		if ((i + fr) & (3 if G703 and r.d > 170.0 else 1)) != 0 and not r.get("g652on", false): continue
		_look(r, cp, r.g652t); r.g652t = 0.0
	for r in extra:
		if is_instance_valid(r.n): _look(r, cp, dt, 24.0)       # always on the move

func _look(r: Dictionary, cp: Vector3, dt: float, far := NEAR) -> void:
	var n: Node3D = r.n
	var ap: AnimationPlayer = r.ap
	if ap == null or not is_instance_valid(ap): return
	var pos := n.global_position; var yaw := n.global_rotation.y
	var s = r.get("g652")
	if s == null:
		r.g652 = {pos = pos, yaw = yaw, vel = Vector3.ZERO, om = 0.0}; return
	var d: Vector3 = pos - s.pos; d.y = 0.0
	var om := angle_difference(s.yaw, yaw) / dt
	s.pos = pos; s.yaw = yaw
	if d.length() > 0.5: s.vel = Vector3.ZERO; s.om = 0.0; return
	var still := G703 and d.length() < 0.04 * dt            # a stop is seen at once
	s.vel = (s.vel as Vector3).lerp(d / dt, 1.0 - exp((-40.0 if still else -12.0) * dt)); s.om = lerpf(s.om, om, 1.0 - exp(-12.0 * dt))
	var m = n.get_meta("g652m") if n.has_meta("g652m") else null
	r.g652on = false
	var v: float = (s.vel as Vector3).length()
	var stand: bool = String(ap.current_animation) in STAND
	var ok: bool = v < V.y and stand and n.is_visible_in_tree() and cp.distance_squared_to(pos) < (maxf(far, FAR) if G703 else far) ** 2 and not C498.off(pos)
	var going := v > V.x or absf(s.om) > TURN
	var cap := CAP
	if G703:
		if not stand: s.walk = 0.35
		elif s.get("walk", 0.0) > 0.0: s.walk -= dt; going = true      # the clips are still blending out of the stride
		cap = CAP7 if cp.distance_squared_to(pos) < NEAR * NEAR else FAR_CAP
	if m == null:
		if not ok or not going or busy >= cap: return
		m = _mod(n, ap, String(r.sp) if r.has("sp") else _species(r))
		if m == null: n.set_meta("g652m", null); return
	if m.feet:
		r.g652on = true
		if not ok: m.stop()
		else: busy += 1; m.vel = s.vel; m.om = s.om; m.going = going
	elif ok and going and busy < cap:
		busy += 1; m.start(); m.vel = s.vel; m.om = s.om; m.going = true

func _species(r: Dictionary) -> String:
	if r.p != null: return String(r.p.species)
	return String((r.n.get_meta("c77", {}) as Dictionary).get("sp", "frog"))
