extends RefCounted
## vhit448 (H248): Vesk's body shows each hit he takes. `--no-vhit448` = off (the old flinch: a 20 deg rock-back the same
## for every hit, from every side, while aiming and in locked scenes too, plus the hit clip; vhit448_probe.gd).
## Visual only: control, speed, knockback (knock318), i-frames and damage are untouched.
##   LEAN    the body tips away from where the hit came from (front: back, behind: forward, a side: the other side),
##           sized by tier with impact267's names: light (a shot from range) 6 deg, medium (a bump, within 3 m) 11, heavy
##           (2+ damage: a slam) 17; up in 0.05 s, eased out by 0.3 s
##   TWIST   a side hit turns the shoulders away (5 / 9 / 14 deg), and the dome jolts (the head snaps 4 / 7 / 10 deg)
##   AIMING  while aiming or firing there is no lean, twist, jolt or hit clip, so the reaction never moves the gun (the
##           old flinch threw it 3.5-15.4 deg off; what is left, 2.5-9 deg, is the unchanged knockback slide: the same with the reaction fully off)
##   LOCKED  nothing in cutscenes or locked scenes (Game.input_locked)
## The red flash, the hurt sound and the HUD arrows stay as they are.

static var ON := not OS.get_cmdline_user_args().has("--no-vhit448")

const H495 := preload("res://scripts/level/hurt495/hurt495.gd")
const LEAN := [6.0, 11.0, 17.0]
const TWIST := [5.0, 9.0, 14.0]
const JOLT := [4.0, 7.0, 10.0]
const ATTACK := 0.05
const DUR := 0.3
const CONTACT := 3.0

static var _t := 9.0          # since the hit
static var _tier := 0
static var _side := Vector2.ZERO   # where the hit came from, body frame: x = his left, y = his front
static var _pend_n := 0
static var _pend_from := Vector3.INF
static var _pend := false
static var _seen := -1      # combat.dmg_taken at the last hit: the drop is this hit's damage
static var _aim := false
static var _locked := false
static var applied := Vector3.ZERO  # probe: (pitch, roll, twist) degrees applied this tick
static var _connected := false

static func setup(p) -> void:
	if not ON or _connected: return
	_connected = true
	Game.player_hurt.connect(func(_h):
		_pend = true
		var dt_now := int(Game.combat.dmg_taken) if Game.combat else 0
		_pend_n = maxi(1, dt_now - _seen) if _seen >= 0 and dt_now >= _seen else 1
		_seen = dt_now
		_pend_from = Vector3.INF)
	Game.player_hit_from.connect(func(pos): _pend_from = pos)

## player._animate: the body's pitch (+ = back) this tick, in radians (replaces the old flinch)
static func pitch(p, dt: float) -> float:
	if _pend: _resolve(p)
	_t += dt
	_aim = p.aim_hold > 0.0 or Input.is_action_pressed("fire")
	_locked = Game.input_locked
	if H495.ko(): return deg_to_rad(H495.BUCKLE) * H495.ko_k() * _side.y   # hurt495: he buckles away from the hit that knocked him out
	var k := _k()
	if k <= 0.0 or _aim or _locked: applied = Vector3.ZERO; return 0.0
	var a := deg_to_rad(LEAN[_tier]) * k
	applied.x = rad_to_deg(a * _side.y); applied.y = rad_to_deg(a * _side.x)
	return a * _side.y

## player._animate: the body's roll (+ = toward his right) this tick
static func roll(_p) -> float:
	if H495.ko(): return deg_to_rad(H495.BUCKLE) * H495.ko_k() * _side.x
	var k := _k()
	if k <= 0.0 or _aim or _locked: return 0.0
	return deg_to_rad(LEAN[_tier]) * k * _side.x

## vesk_anim._events: may the hit clip play
static func clip_ok(p) -> bool:
	return not (p.aim_hold > 0.0 or Input.is_action_pressed("fire") or Game.input_locked)

## vesk_anim.bones_post, last: the shoulder twist and the dome jolt
static func bones(A, _dt: float) -> void:
	var k := _k()
	if k <= 0.0 or _locked or _aim: applied.z = 0.0; return
	var tw := deg_to_rad(TWIST[_tier]) * k * _side.x
	applied.z = rad_to_deg(tw)
	if tw != 0.0:
		A._turn("spine", Vector3.UP, tw * 0.5)
		A._turn("chest", Vector3.UP, tw * 0.5)
	var j := deg_to_rad(JOLT[_tier]) * k
	A._turn("head", Vector3.RIGHT, -j * _side.y)
	A._turn("head", Vector3.UP, j * _side.x * 0.6)

static func _k() -> float:
	if _t >= DUR: return 0.0
	if _t < ATTACK: return _t / ATTACK
	var u := 1.0 - (_t - ATTACK) / (DUR - ATTACK)
	return u * u

static func _resolve(p) -> void:
	_pend = false
	_t = 0.0
	var near := _pend_from != Vector3.INF and Vector2(_pend_from.x - p.global_position.x, _pend_from.z - p.global_position.z).length() < CONTACT
	_tier = 2 if _pend_n >= 2 else (1 if near or _pend_from == Vector3.INF else 0)
	if _pend_from == Vector3.INF: _side = Vector2(0, 1); return   # no source (a fall, a scripted knock): rock back
	var d: Vector3 = _pend_from - p.global_position; d.y = 0
	if d.length() < 0.01: _side = Vector2(0, 1); return
	d = d.normalized()
	var fw := Vector3(sin(p.face_yaw), 0, cos(p.face_yaw))
	var lf := Vector3(cos(p.face_yaw), 0, -sin(p.face_yaw))   # his left (+X at yaw 0)
	_side = Vector2(d.dot(lf), d.dot(fw))
	_pend_n = 0; _pend_from = Vector3.INF

## the tier of the last hit for the probe (light / medium / heavy)
static func tier_name() -> String:
	return ["light", "medium", "heavy"][_tier]
