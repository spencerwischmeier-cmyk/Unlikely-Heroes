extends Node
## enemy122 (2026-12-07): fluid motion and believable reactions for level 1's bots. `--no-enemy122` turns all of it off.
## A small child node ("E122") of a Scrap Roller / Plated Roller, Work-Crew Roller or Tin Hornet (and, via attach_boss(), the
## Crane Bot's turret). It runs after the bot's own physics tick and only adds to the MESH (model rotation and scale, the
## turret, the riveter arm), never to the body: speeds, hitboxes, timings, damage and AI decisions are untouched.
##   Weight      the body lags its own acceleration: it leans back as it pulls away, forward as it brakes and into a turn,
##               on a springy second-order lean that overshoots a touch (the hornet more, the crane a little on its turret)
##   Anticipation  a Scrap Roller crouches for a beat as it lights its fuse and when it takes its turn to rush; a hornet
##               rears back while it charges its shot and snaps forward as it fires; a crew roller's riveter kicks and the
##               body rocks back from the shot
##   Landing     a squash that springs back (drop-ins, hops, knock-backs)
##   Hit         a squash-and-spring on contact on top of the existing flinch, and a dizzy side-to-side wobble while staggered
##   Idle        a slow breath while it stands (a bot that waits no longer freezes)
##   Death       the plain "pop apart" death gets a short squash, white-hot swell and stretch before it bursts (pop_tell())
## Cost: one script per bot, a few floats, no materials, no instance uniforms, no new meshes, nothing allocated per frame.

const X129 := preload("res://scripts/level/fix129/fix129.gd")
const X135 := preload("res://scripts/level/fix135/fix135.gd")
static var off: bool = OS.get_cmdline_user_args().has("--no-enemy122")

var bot: Node3D
var frame: Node3D            # whose basis the lean is expressed in (the bot, or the crane's turret)
var tgt: Node3D              # what gets tilted (the bot's model, or the crane's turret)
var kind := ""
var sv := Vector3.ZERO       # lagging copy of the velocity: (v - sv) is the acceleration the body "feels"
var lean := Vector2.ZERO     # x: pitch, y: roll, radians (added to the model's rotation)
var lean_v := Vector2.ZERO
var sq := 0.0                # squash amount (1 = a full crouch), a spring toward sq_goal
var sq_v := 0.0
var sq_goal := 0.0
var hold := 0.0              # keeps sq_goal up for a moment (the crouch), then lets the spring release
var prev_state := ""
var prev_floor := true
var prev_vy := 0.0
var prev_flash := 0.0
var prev_commit := false
var prev_shoot := -1.0
var prev_aim := false
var ph := randf() * TAU
var k_lag := 0.05            # lean per m/s of lag
var lag_rate := 6.0          # how fast the lagging velocity catches up (1/s)
var lean_max := 0.16
var last_pos := Vector3.ZERO

## Hook from enemy.gd's tick_common (first tick): put the layer on the bot types that want it.
static func attach(b: Node3D) -> void:
	if off or b.model == null: return
	var k: String = b.kind()
	if k not in ["roller", "crew_roller", "hornet"]: return
	var n: Node = (load("res://scripts/chars/enemy122.gd") as GDScript).new()
	n.name = "E122"
	n.set("bot", b); n.set("kind", k); n.set("frame", b); n.set("tgt", b.model)
	if k == "hornet": n.set("k_lag", 0.07); n.set("lag_rate", 4.0); n.set("lean_max", 0.34)
	b.add_child(n)

## Hook from cranebot.gd _ready: the turret rocks a little as the heavy tracks start and stop and as it swings round.
static func attach_boss(b: Node3D, turret: Node3D) -> void:
	if off or turret == null: return
	var n: Node = (load("res://scripts/chars/enemy122.gd") as GDScript).new()
	n.name = "E122"
	n.set("bot", b); n.set("kind", "boss"); n.set("frame", turret); n.set("tgt", turret)
	n.set("k_lag", 0.035); n.set("lag_rate", 2.2); n.set("lean_max", 0.07)
	b.add_child(n)

func _physics_process(dt: float) -> void:
	if dt <= 0.0 or not is_instance_valid(bot) or tgt == null or not is_instance_valid(tgt): return
	if kind == "boss": _boss(dt); return
	if bot.dead: return
	var held: bool = bot.paused()
	var fl: bool = bot.is_on_floor() if kind != "hornet" else false
	var v: Vector3 = bot.velocity
	if kind != "hornet": v.y = 0.0
	if held: v = Vector3.ZERO
	sv = sv.lerp(v, 1.0 - exp(-lag_rate * dt))
	var lag: Vector3 = frame.global_basis.inverse() * (v - sv)
	var tx := clampf(-lag.z * k_lag, -lean_max, lean_max)       # accelerating forward: the top lags back
	var tz := clampf(lag.x * k_lag, -lean_max, lean_max)
	var sp := Vector2(v.x, v.z).length()
	# --- triggers
	var hit_now: bool = bot.flash > prev_flash + 0.3
	prev_flash = bot.flash
	var landed := false
	if kind != "hornet":
		if fl and not prev_floor and prev_vy < -3.5: landed = true
		if not fl: prev_vy = bot.velocity.y
		prev_floor = fl
	if landed: sq_v += minf(9.0, -prev_vy * 0.7)
	if hit_now: sq_v += (5.0 + 4.0 * minf(1.0, float(bot.last_hit) / 3.0)) * (1.7 if (not X129.off and kind == "roller" and bot.get("plated") == true) else 1.0)   # fix129: the Plated Roller's push reads bigger
	match kind:
		"roller": _roller_triggers()
		"crew_roller": _crew_triggers()
		"hornet":
			var ch := 0.0
			if bot.aiming: ch = clampf(1.0 - bot.fire_t / 0.95, 0.0, 1.0)
			sq_goal = -0.22 * ch               # stretches up as it rears
			tx += -0.2 * ch                    # rears back while it charges...
			if prev_aim and not bot.aiming and bot.fire_t > 2.2:    # ...and snaps forward as the shot leaves
				lean_v.x += 5.5; sq_v += 4.0
			prev_aim = bot.aiming
	# --- crouch hold
	if hold > 0.0:
		hold -= dt
		if hold <= 0.0 and kind != "hornet": sq_goal = 0.0
	# --- springs (second order, a little overshoot)
	var w := 16.0
	lean_v.x += ((tx - lean.x) * w * w - lean_v.x * 2.0 * w * 0.5) * dt
	lean_v.y += ((tz - lean.y) * w * w - lean_v.y * 2.0 * w * 0.5) * dt
	lean += lean_v * dt
	lean = lean.limit_length(0.5)
	var ws := 26.0
	sq_v += ((sq_goal - sq) * ws * ws - sq_v * 2.0 * ws * 0.42) * dt
	sq = clampf(sq + sq_v * dt, -0.7, 1.3)
	# --- breath and stagger wobble
	var breathe := 0.0
	if kind != "hornet" and sp < 0.5 and not bot.dead: breathe = sin(bot.t * 2.6 + ph) * 0.012
	var wob := 0.0
	if bot.stun > 0.0 and kind != "hornet": wob = sin(bot.t * 19.0) * 0.07 * minf(1.0, bot.stun / 0.25)
	# --- write onto the mesh (the bot re-sets these every tick, so nothing accumulates)
	tgt.rotation += Vector3(lean.x, 0.0, lean.y + wob)
	if sq != 0.0 or breathe != 0.0:
		var s := sq * (0.5 if kind == "hornet" else 1.0)
		tgt.scale *= Vector3(1.0 + s * 0.09, 1.0 - s * 0.2 + breathe, 1.0 + s * 0.09)

func _roller_triggers() -> void:
	var st: String = bot.state
	if st != prev_state:
		if st == "fuse": _crouch(0.14, 1.0)          # winds down before the fuse swell
		prev_state = st
	var c: bool = bot.committed
	if c and not prev_commit and st == "chase": _crouch(0.1, 0.55)     # takes its turn: digs in
	prev_commit = c

func _crew_triggers() -> void:
	var s: float = bot.shoot_t
	if prev_shoot >= 0.0 and s < 0.0 and not bot.dead:
		# the riveter fires: the arm kicks and the body rocks back from the shot
		if bot.arm: bot.arm.rotation.x += 0.75
		var d: Vector3 = bot.player.global_position - bot.global_position; d.y = 0
		if d.length() > 0.1:
			var l: Vector3 = frame.global_basis.inverse() * d.normalized()
			lean_v += Vector2(-l.z, l.x) * 2.6      # the top moves away from Vesk
		sq_v += 3.0
	prev_shoot = s

func _crouch(secs: float, amount: float) -> void:
	sq_goal = amount; hold = secs

## The crane's turret: leans with the lag of the tracks (position) and into a turn. Added on top of its hit rock.
func _boss(dt: float) -> void:
	if bot.get("state") in ["intro", "dying", "rip", "off"]:
		last_pos = bot.position; sv = Vector3.ZERO; return
	var v: Vector3 = (bot.position - last_pos) / dt if last_pos != Vector3.ZERO else Vector3.ZERO
	last_pos = bot.position
	v.y = 0.0
	if v.length() > 6.0: v = Vector3.ZERO      # a teleport (phase change), not driving
	sv = sv.lerp(v, 1.0 - exp(-lag_rate * dt))
	var lag: Vector3 = frame.global_basis.inverse() * (v - sv)
	var tx := clampf(-lag.z * k_lag, -lean_max, lean_max)
	var tz := clampf(lag.x * k_lag, -lean_max, lean_max)
	var w := 7.0
	lean_v.x += ((tx - lean.x) * w * w - lean_v.x * 2.0 * w * 0.4) * dt
	lean_v.y += ((tz - lean.y) * w * w - lean_v.y * 2.0 * w * 0.4) * dt
	lean += lean_v * dt
	tgt.rotation.x += lean.x
	tgt.rotation.z += lean.y

## The plain "pop apart" death with a beat of build-up: a squash, a white-hot swell, a stretch, then the burst.
## Returns true when it took over (the bot bursts and frees itself at the end).
static func pop_tell(b: Node3D) -> bool:
	if off or b.model == null or b.has_meta("hr_fell") or not b.is_inside_tree(): return false
	var m: Node3D = b.model
	var s0: Vector3 = m.scale
	if b.get(&"shade_lift"): preload("res://scripts/level/g1035/g1035.gd").drop(b)     # g1035
	for mat in b.flash_mats:
		var sm := mat as StandardMaterial3D
		if X129.off: sm.emission_energy_multiplier = 2.5
		elif X135.off: sm.emission = Color(1.0, 0.62, 0.28); sm.emission_energy_multiplier = 1.5
		else: sm.emission = Color(0.95, 0.34, 0.1); sm.emission_energy_multiplier = 0.7     # fix135: deep warm, not a cream silhouette     # fix129: a hot orange swell, the bot stays readable
	var tw: Tween = b.create_tween()
	preload("res://scripts/level/eanim495/eanim495.gd").fall(b, null, 0.13)     # eanim495: shot down in mid-air
	tw.tween_property(m, "scale", s0 * Vector3(1.22, 0.74, 1.22), 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "scale", s0 * Vector3(0.82, 1.3, 0.82), 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_callback(preload("res://scripts/level/o802/o802.gd").end.bind(b))     # o802
	return true
