extends Node
## eanim495 (H331, 2026-12-21): the Scrap Roller, Plated Roller, Tin Hornet and Work Crew read alive and weighty in motion.
## `--no-eanim495` puts the old motion back. Drawn motion only: speeds, hitboxes, tells, timings, damage and decisions are
## untouched (the one body that moves is a bot already dead, falling instead of hanging in the air). No global RNG draws.
## Report: /mnt/project-files/manager/eanim495/report.md. Logger and driver: eanim495_log.gd.
## Called from the bots (one-line hooks, static):
##   bob()        the head bob of a rolling bot runs on its own phase. It was sin(clock * speed): every small change of speed
##                jumped the phase, more the longer the bot had lived, so the head buzzed up and down instead of bobbing.
##   fuse_scale() a roller's fuse swell grows from the size it is (the night shift's bigger rollers shrank 7% as they lit up)
##   (botmove355 also takes the squash it eases from `pop_drawn`: every hop and landing blinked the bot 18% smaller for a tick)
##   wake_k()     the wake-up shake fades in and out instead of starting and stopping mid-swing
##   hammer()     the crew's hammer arm lifts, hangs and strikes (it dropped slowly and jerked upward)
##   look_yaw()   a roller looking round, or noticing Vesk, turns its head that way (botmove355's travel heading hid it)
##   fall()       a bot shot down in mid-air (on its cable, mid-hop) keeps falling through its death instead of hanging there
## This node, after botmove355 (1000) and before eground328 (2000):
##   Heads    lean into the way they really roll, forward, back or sideways, and so bank through a turn
##   Loose    the night shift's antenna whips, its toolbox rattles, and a crew riveter sways on its shoulder (springs)
##   Hornet   a hit tips it away from the blow whichever way it faces; it noses down to close in and rears to back off; its
##            lean follows its speed over ~0.1 s; its dive spin winds one way to a stop; held still, it goes on hovering
static var ON: bool = not OS.get_cmdline_user_args().has("--no-eanim495")

const SPIN := TAU * 2.0           # the hornet's dive: two turns
const ARM_KEEP := 20.0            # enemy_crew_roller eases its arm at this rate
var st := {}                      # bot instance id -> state

# ---- hooks

static func _mine(b: Node) -> bool:
	return ON and b.react_mass < 2.0          # (not the Crew Chief)

## the angle whose |sin| is the head bob: `w` radians a second
static func bob(b: Node, w: float, dt: float) -> float:
	if not _mine(b): return b.t * w
	var p: float = fmod(float(b.get_meta(&"e495_bob", 0.0)) + w * dt, PI)
	b.set_meta(&"e495_bob", p)
	return p

static func fuse_scale(b: Node, swell: float) -> Vector3:
	return (b.model.scale if ON else Vector3.ONE) * (1.0 + swell)

static func wake_k(left: float, whole: float) -> float:
	return sin(PI * clampf(left / whole, 0.0, 1.0)) * 1.25 if ON else 1.0

static func hammer(b: Node) -> float:
	if not _mine(b): return -0.9 + absf(sin(b.t * 12.0)) * 1.3
	var p := fmod(b.t * 12.0 / PI, 1.0)             # one blow (the same beat as before): up over two thirds, down in one
	return 0.4 - 1.3 * (smoothstep(0.0, 0.66, p) if p < 0.66 else 1.0 - pow((p - 0.66) / 0.34, 2.0))

## botmove355._head: the way a roller that hasn't started its fight wants to look, or NAN (it looks where it rolls)
static func look_yaw(b: Node) -> float:
	if not ON or not b.has_meta(&"f228"): return NAN
	var d: Dictionary = b.get_meta(&"f228")
	if int(d.ph) == 1 and b.player:
		var to: Vector3 = b.player.global_position - b.global_position
		return atan2(to.x, to.z)
	if int(d.ph) == 0 and float(d.look_t) > 0.0: return float(d.look_a) + sin(b.t * 2.2 + float(d.seed)) * 0.5
	return NAN

## hit_react.death: is this bot dying in the air? Then it goes on falling for the `dur` of its death (to the floor at most),
## on its death's tween `tw` or, with null, on one of its own.
static func fall(b: Node, tw: Tween, dur: float) -> bool:
	if not _mine(b) or b.flier or b.is_on_floor(): return false
	var y0: float = b.global_position.y
	var v0: float = b.velocity.y
	var q := PhysicsRayQueryParameters3D.create(b.global_position + Vector3(0, 0.3, 0), b.global_position - Vector3(0, 12, 0), 1)
	var h: Dictionary = b.get_world_3d().direct_space_state.intersect_ray(q)
	var lo: float = minf(y0, float(h.position.y)) if h else y0 - 12.0
	if tw == null: tw = b.create_tween()
	tw.tween_method(func(s: float): b.global_position.y = maxf(lo, y0 + v0 * s - 12.5 * s * s), 0.0, dur, dur)
	return true

# ---- the late layer

func _ready() -> void:
	process_physics_priority = 1100
	process_mode = Node.PROCESS_MODE_PAUSABLE

static var us := 0                # cost meter (read by eanim495_log.gd)
static var ticks := 0
func _physics_process(dt: float) -> void:
	if dt <= 0.0: return
	var t0 := Time.get_ticks_usec()
	_tick(dt)
	us += Time.get_ticks_usec() - t0; ticks += 1

func _tick(dt: float) -> void:
	var seen := 0
	for b in get_tree().get_nodes_in_group("bots"):
		if not is_instance_valid(b) or b.get("dead") != false or b.get("model") == null: continue
		var id: int = b.get_instance_id()
		var s: Dictionary = st.get(id, {})
		if s.is_empty():
			s = _init_bot(b); st[id] = s
		s.seen = Engine.get_physics_frames(); seen += 1
		match String(s.kind):
			"roller", "crew_roller": _ground(b, s, dt)
			"hornet": _hornet(b, s, dt)
	if st.size() > seen:
		var f := Engine.get_physics_frames()
		for id in st.keys(): if int(st[id].seen) != f: st.erase(id)

func _init_bot(b: Node) -> Dictionary:
	var k := String(b.call("kind")) if b.has_method("kind") else ""
	var s := { kind = k if k in ["roller", "crew_roller", "hornet"] and _mine(b) else "", seen = 0, v = Vector3.ZERO, sv = Vector3.ZERO, first = true,
		part = null, pr = Vector3.ZERO, a = Vector2.ZERO, av = Vector2.ZERO, arm = 0.0, armv = 0.0, arm_off = 0.0 }
	if s.kind in ["roller", "crew_roller"] and b.cap:
		s.part = b.cap.get_node_or_null("loose495")
		if s.part: s.pr = (s.part as Node3D).rotation
	return s

func _ground(b: Node, s: Dictionary, dt: float) -> void:
	var cap: Node3D = b.cap
	if cap == null: return
	var held: bool = b.paused()
	var v: Vector3 = Vector3.ZERO if held else b.velocity
	if s.first: s.v = v; s.sv = v; s.first = false
	var acc: Vector3 = (v - (s.v as Vector3)) / dt         # m/s2 (a landing or a knock is one big tick)
	s.v = v
	var hb: Basis = cap.global_basis.orthonormalized().inverse()
	# heads: into the travel, whichever way they face
	var flat := Vector3(v.x, 0, v.z)
	var sv: Vector3 = (s.sv as Vector3).lerp(flat, 1.0 - exp(-6.0 * dt)); s.sv = sv
	var yb := Basis(Vector3.UP, cap.rotation.y).inverse()
	var lv: Vector3 = yb * sv
	cap.rotation.z = clampf(-lv.x * 0.05, -0.2, 0.2)
	if s.kind == "roller" and not held and String(b.state) == "chase": cap.rotation.x = clampf(lv.z * 0.05, -0.2, 0.25)
	# loose bits: a spring dragged about by the head
	var la: Vector3 = (hb * acc).limit_length(160.0)
	if s.part:
		var box: bool = s.kind == "crew_roller"
		var w := 26.0 if box else 15.0
		var g := 0.35 if box else 1.0
		var a: Vector2 = s.a; var av: Vector2 = s.av
		av += (Vector2(-la.z - la.y * 0.25, la.x) * 1.6 * g - a * w * w - av * 2.0 * w * 0.12) * dt
		a = (a + av * dt).limit_length(0.6 * g)
		s.a = a; s.av = av
		(s.part as Node3D).rotation = (s.pr as Vector3) + Vector3(a.x, 0, a.y)
	# the riveter: sways on its shoulder while it isn't at work (its own ease runs first, on last tick's angle)
	if s.kind == "crew_roller" and b.arm:
		var arm: Node3D = b.arm
		var base: float = arm.rotation.x - float(s.arm_off) * (1.0 if held else exp(-ARM_KEEP * dt))
		var busy: bool = b.shoot_t >= 0.0 or b.build_t > 0.0
		var x: float = s.arm; var xv: float = s.armv
		xv += (((la.z * 0.9 - la.y * 0.7) if not busy else 0.0) - x * 170.0 - xv * 7.0) * dt
		x = clampf(x + xv * dt, -0.3, 0.3)
		s.arm = x; s.armv = xv; s.arm_off = x
		arm.rotation.x = base + x

func _hornet(b: Node, s: Dictionary, dt: float) -> void:
	var inner: Node3D = b.inner
	if inner == null: return
	var held: bool = b.paused()
	var bb: Basis = (b.global_basis as Basis).orthonormalized().inverse()
	# the hit lean is about a world axis, the model turns in the hornet's own frame
	var ln: Vector3 = b.lean
	b.model.rotation += bb * ln - ln
	var t: float = b.t
	if held:
		# held still by a scene: it hovers where it is (the bot's own tick stops before it gets here)
		b.call("_flap", 1.0)
		s.sv = (s.sv as Vector3) * exp(-4.0 * dt)
		inner.position = Vector3(sin(t * 61.0) * 0.012, inner.position.y, 0)
		var y := sin(t * 2.4) * 0.08 + sin(t * 53.0) * 0.012 + float(b.get_meta("f129_lift", 0.0))
		inner.position.y = lerpf(inner.position.y, y, 1.0 - exp(-12.0 * dt))
		inner.rotation.z = sin(t * 2.0) * 0.08 + clampf(-(s.sv as Vector3).x * 0.05, -0.5, 0.5)
		inner.rotation.x = sin(t * 3.1) * 0.06 + clampf((s.sv as Vector3).z * 0.035, -0.22, 0.22)
		return
	var vl: Vector3 = bb * (b.velocity as Vector3)
	if s.first: s.sv = vl; s.first = false
	var sv: Vector3 = (s.sv as Vector3).lerp(vl, 1.0 - exp(-10.0 * dt)); s.sv = sv
	# lean: botmove355's own-sideways term, eased; plus the nose
	inner.rotation.z += clampf(-sv.x * 0.05, -0.5, 0.5) - (clampf(-vl.x * 0.05, -0.5, 0.5) if not B355.off else clampf(-b.velocity.x * 0.05, -0.5, 0.5))
	inner.rotation.x += clampf(sv.z * 0.035, -0.22, 0.22)
	if b.spawn_t > -0.1:
		# the dive (enemy_hornet._arrive): it wound up 250 degrees, then unwound them as the wings opened
		var k := clampf(1.0 - float(b.spawn_t), 0.0, 1.0)
		var u := clampf(k / 0.7, 0.0, 1.0)
		inner.rotation.z += SPIN * (1.0 - (1.0 - u) * (1.0 - u)) - (1.0 - smoothstep(0.35, 0.7, k)) * k * SPIN

const B355 := preload("res://scripts/level/botmove355/botmove355.gd")
