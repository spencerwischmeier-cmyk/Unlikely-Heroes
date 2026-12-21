extends RefCounted
## vidle441 (H241): Vesk looks alive when the player stops (hooks in scripts/vesk_anim.gd; `--no-vidle441` = off).
## Same clips, same skeleton; no new model or animation, Dodger and Vesk's look untouched. The probe
## (vidle441_probe.gd) found him standing on one idle loop with one variation (the look-around clip at 9 s, then
## nothing for 14-22 s), the head never turning to Dodger while he talks, and nothing looked at without a bot near.
##   VARIATION  standing still, something happens every 4-7 s (the first at 4.5-6.5 s): the look-around clip (at most
##              once every 25 s), a glance to one side, or a weight shift. Just after a fight (a bot near or aiming in
##              the last 20 s) the first one is the catch-your-breath clip.
##   LOOK       standing still and not aiming or firing, the head turns to: Dodger while he or Vesk has a line (within 16 m),
##              a citizen who just called out or waved (within 14 m, 2.5 s), a bot coming in (within 25 m: the old look
##              only saw bots within 11 m), else the glance. Aiming keeps the old rule: the head is on the aim point.
##   BREATH     a slow chest rise and a weight sway under the idle clip, a little more on a moving deck, so a long stand
##              is never one clean loop.
## Movement, aim, camera and timing are unchanged; everything here only poses bones after the clip.

static var ON := not OS.get_cmdline_user_args().has("--no-vidle441")

static var _kind := ""        # the head look's target this tick (probe)
static var _fidget := ""      # a vidle441 fidget playing (probe)
static var _fid_t := 0.0
static var _next := 5.5       # idle seconds to the next variation
static var _look_cd := 0.0    # the look-around clip's own cooldown
static var _fight_t := 99.0   # seconds since a bot was near or he aimed
static var _breath_owed := false
static var _prev_idle := 0.0
static var _glance := Vector3.ZERO   # model-space direction of a glance
static var _noticed := Vector3.INF
static var _noticed_t := 99.0
static var _ph := RandomNumberGenerator.new().randf() * TAU   # load495: not the global randf (this runs when the script compiles, on a loader thread, while blob262 pins the build's seed)
static var _sway := 0.0
static var _t := 0.0
static var _eyes := Vector3.INF
static var _bot: Node3D = null
static var _hooked := false
static var _speaker := ""

const FIRST := Vector2(4.5, 6.5)
const EVERY := Vector2(4.0, 7.0)
const LOOK_CD := 25.0
const DODGER_R := 16.0
const NOTICE_R := 14.0
const BOT_R := 25.0

static func reset() -> void:
	_kind = ""; _fidget = ""; _fid_t = 0.0; _next = randf_range(FIRST.x, FIRST.y); _prev_idle = 0.0

## the idle look is only a glance this tick (a hook he can grab wins over it)
static func glancing() -> bool:
	return _kind == "glance"

static func fidget_kind() -> String:
	return _fidget

## a citizen called out / waved (crowd_audio._react)
static func noticed(pos: Vector3) -> void:
	_noticed = pos; _noticed_t = 0.0

## what the head look is on this tick (for the probe): aim / bot / hook / dodger / citizen / glance / ""
static func look_kind(p) -> String:
	var A = p.apol
	if A == null: return ""
	if p.aim_hold > 0.0: return "aim"
	if _kind == "glance" and p.hook_target: return "hook"
	if _kind != "": return _kind
	if A.look_target and is_instance_valid(A.look_target): return "bot"
	if p.hook_target: return "hook"
	return ""

static func _still(p) -> bool:
	return p.grounded and not p.riding and p.swing_hook == null and p.melee_t <= 0.0 and p.dash_t <= 0.0 and not p.sliding \
		and Vector2(p.velocity.x - p.get_platform_velocity().x, p.velocity.z - p.get_platform_velocity().z).length() < 0.6

## vesk_anim.pick, standing still (instead of the old 9 s / 14-22 s look-around): the next variation
static func idle_pick(A, dt: float) -> void:
	var p = A.p
	if A.idle_t < _prev_idle: _next = randf_range(FIRST.x, FIRST.y)   # a new stand
	_prev_idle = A.idle_t
	_look_cd -= dt
	if _fight_t < 20.0 and A.idle_t < 0.3: _breath_owed = true
	if p.aim_hold > 0.0 or Input.is_action_pressed("fire"):
		_fidget = ""; A._go("idle", 0.25); return
	if _breath_owed and A.idle_t > 1.2 and A.anim.has_animation("m/breath"):
		_breath_owed = false; _next = A.idle_t + randf_range(EVERY.x, EVERY.y) + 2.6
		A._shot("m/breath", 2.6, 0.3); return
	if A.idle_t >= _next:
		_next = A.idle_t + randf_range(EVERY.x, EVERY.y)
		var r := randf()
		if _look_cd <= 0.0 and r < 0.4 and A.anim.has_animation("m/look"):
			_look_cd = LOOK_CD
			_next += 4.0
			A._shot("m/look", A.anim.get_animation("m/look").length - 0.3, 0.4); return
		if r < 0.75:
			_fidget = "glance"; _fid_t = randf_range(1.4, 2.4)
			var side := -1.0 if randf() < 0.5 else 1.0
			_glance = Vector3(sin(side * randf_range(0.55, 0.95)), randf_range(-0.12, 0.1), cos(side * randf_range(0.55, 0.95)))
		else:
			_fidget = "shift"; _fid_t = randf_range(1.8, 2.6)
	A._go("idle", 0.25 if p.cur_anim != "m/stop" else 0.35)

## vesk_anim.bones_post: a target for the head when nothing else has one (INF = none). Never while aiming or firing.
static func idle_target(A, dt: float) -> Vector3:
	var p = A.p
	_t += dt
	_noticed_t += dt
	_fid_t -= dt
	if _fid_t <= 0.0 and _fidget != "": _fidget = ""
	if p.aim_hold > 0.0 or (A.look_target and is_instance_valid(A.look_target)): _fight_t = 0.0
	else: _fight_t += dt
	_kind = ""; _eyes = Vector3.INF
	if not ON or p.aim_hold > 0.0 or Input.is_action_pressed("fire") or not _still(p): return Vector3.INF
	var head: Vector3 = p.global_position + Vector3(0, 1.6, 0)
	# Dodger while he (or Vesk, talking to him) has a line: not a citizen's or Grudd's
	if not _hooked and Snd.has_signal("line_started"):
		_hooked = true
		Snd.line_started.connect(func(_id, sp, _tx): _speaker = str(sp).to_lower())
	if Snd.talking() and _speaker in ["dodger", "vesk"]:
		var dgn: Node = Game.main.get_node_or_null("Dodger") if Game.main else null
		var dg = dgn.get("drone") if dgn else null
		if is_instance_valid(dg) and dg is Node3D and (dg as Node3D).global_position.distance_to(head) < DODGER_R:
			_kind = "dodger"; _eyes = (dg as Node3D).global_position; return _eyes
	# a citizen who just called out
	if _noticed_t < 2.5 and _noticed != Vector3.INF and _noticed.distance_to(head) < NOTICE_R:
		_kind = "citizen"; _eyes = _noticed; return _noticed
	# a bot coming in (the old look sees them within 11 m)
	if p.combat and p.combat.has_method("nearest_target") and int(_t * 4.0) != int((_t - dt) * 4.0):
		_bot = p.combat.nearest_target(p.global_position, BOT_R)
	var b = _bot
	if b and is_instance_valid(b) and b.has_method("center") and not b.dead:
		_kind = "bot"; _eyes = b.center(); return _eyes
	if _fidget == "glance":
		_kind = "glance"; _eyes = head + p.model.global_basis * (_glance * 6.0); return _eyes
	return Vector3.INF

## player._face: where the pupils look while the idle head look has a target (INF = straight ahead, as before)
static func eyes() -> Vector3:
	return _eyes if ON else Vector3.INF

## vesk_anim.bones_post, last: breath and weight sway under the idle clip (and the shift fidget)
static func pose(A, dt: float) -> void:
	if not ON: return
	var p = A.p
	var want := 0.0
	if _still(p) and p.cur_anim == "idle" and p.aim_hold <= 0.0: want = 1.0
	_sway = lerpf(_sway, want, 1.0 - exp(-2.0 * dt))
	if _sway < 0.01: return
	var deck: float = clampf(p.get_platform_velocity().length() / 4.0, 0.0, 1.0)
	var shift := 0.0
	if _fidget == "shift": shift = sin(PI * clampf(1.0 - _fid_t / 2.4, 0.0, 1.0))
	var br := sin(_t * TAU * 0.22) * 0.022 * _sway
	var sw := (sin(_t * TAU * 0.075 + _ph) * 0.03 * (1.0 + deck) + shift * 0.07) * _sway
	A._turn("chest", Vector3.RIGHT, -br)
	A._turn("spine", Vector3.RIGHT, br * 0.5)
	# (the sway turns the spine, not the pelvis: a pelvis roll lifted one boot ~2.5 cm off the floor)
	A._turn("spine0", Vector3.FORWARD, sw)
	A._turn("chest", Vector3.FORWARD, -sw * 0.5)
