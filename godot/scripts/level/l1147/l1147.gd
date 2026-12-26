extends RefCounted
## l1147 (2026-12-25, `--no-l1147` = off, PC only): people Vesk bumps into, or who jump out of his way (life134), slid 1-4 m/s
## with planted feet while they waved, hopped or looked. crowd256 had a walk clip for that once, but as an extra that was off, and
## citlook496's own strides went past it. Now their legs step while they are moved: the walk clip at the speed they really go,
## backwards when they back off, hips turned toward the way they go. A wave or hop cut short this way ends in a look, not in
## the rest of the wave. Where they go, how far and how fast is as before.
##   CROWD   crowd256._step, people within its 24 m who stand
##   SCENE   life43/48/70's people, life134's sidestep out and back
const Device := preload("res://scripts/device.gd")
const CL496 := preload("res://scripts/level/citlook496/citlook496.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-l1147") and Device.tier() == "pc"
const G1150 := preload("res://scripts/level/g1150/g1150.gd")
const CLIP := "run2"      # (g1150: or its upright twin when they back off)
const GEST := ["hop", "wave", "shout"]
const STAND := ["idle", "look", "wave", "hop", "shout"]
const V_ON := 0.45      # m/s
const V_OFF := 0.25
const T_ON := 0.04      # s
const T_OFF := 0.1
const HIPS := 1.3       # rad
static var stats := {crowd = 0, scene = 0}

## the walk clip's speed for a body that faces `yaw` and moves by `mv` at v m/s; l keeps back (they back off) and hips (rad)
static func _drive(l: Dictionary, ap: AnimationPlayer, yaw: float, mv: Vector3, v: float, stride: float, dt: float) -> void:
	var goal: float = l.hips
	if mv.length_squared() > 1e-8:
		var off := angle_difference(yaw, atan2(mv.x, mv.z))
		var c := cos(off)
		if not l.has("back") or (c > 0.6 if l.back else c < -0.6): l.back = c < 0.0      # (about sideways: as it was, or the legs flip in mid-step)
		goal = clampf(angle_difference(0.0, off + (PI if l.back else 0.0)), -HIPS, HIPS)
	l.hips = lerpf(l.hips, goal, 1.0 - exp(-14.0 * dt))
	G1150.play(ap, l.get("back", false))
	ap.speed_scale = clampf(v / stride, 0.1, 2.6) * (-1.0 if l.get("back", false) else 1.0)

## crowd256._step. standing: not in a walking state; mv: this frame's move. True while the legs are ours
static func crowd(c, p: Dictionary, r: Dictionary, standing: bool, mv: Vector3, v: float, strides: Dictionary, sc: float, dt: float) -> bool:
	var ap: AnimationPlayer = p.ap
	var on: bool = r.has("l1147")
	var may: bool = standing and p.anim in STAND and not p.has("sl") and strides.has(CLIP)
	if not on:
		_ease(r, dt)
		if not may or v < V_ON: r.l1147_t = 0.0; return false
		r.l1147_t = float(r.get("l1147_t", 0.0)) + dt
		if r.l1147_t < T_ON: return false
		r.l1147 = {hips = float(r.get("l1147_h", 0.0)), still = 0.0}
		stats.crowd += 1
	var l: Dictionary = r.l1147
	l.still = float(l.still) + dt if v < V_OFF else 0.0
	if may and l.still < T_OFF:
		_drive(l, ap, p.node.rotation.y, mv, v, float(strides[CLIP]) * sc, dt)
		r.l1147_h = l.hips; _hips(r)
		return true
	r.erase("l1147"); r.l1147_t = 0.0
	if not may:      # they walk off, duck or sit down: that clip is on its way
		ap.speed_scale = absf(ap.speed_scale)
		if not standing or not G1150.is_walk(ap.current_animation): return false
	var was: String = p.anim
	if was in GEST: c._play(p, "look", 0.25)
	if p.anim == was: ap.play(CL496.clip(p, was) if ap.has_animation(CL496.clip(p, was)) else "idle", 0.25); ap.speed_scale = p.rate
	return false

static func _ease(r: Dictionary, dt: float) -> void:
	if not r.has("l1147_h"): return
	r.l1147_h = float(r.l1147_h) * exp(-10.0 * dt)
	if absf(r.l1147_h) < 0.01: r.l1147_h = 0.0
	_hips(r)
	if r.l1147_h == 0.0: r.erase("l1147_h")

static func _hips(r: Dictionary) -> void:
	if is_instance_valid(r.m): (r.m as Node3D).rotation.y = r.l1147_h

## crowd256._release: out of its range, or gone
static func let_go(p: Dictionary, r: Dictionary) -> void:
	if r.has("l1147_h"): r.l1147_h = 0.0; _hips(r); r.erase("l1147_h")
	if not r.has("l1147"): return
	r.erase("l1147")
	var ap: AnimationPlayer = p.ap
	if ap == null: return
	ap.speed_scale = absf(ap.speed_scale)
	if G1150.is_walk(ap.current_animation) and p.anim in STAND: ap.play(p.anim if ap.has_animation(p.anim) else "idle", 0.2); ap.speed_scale = p.rate

## life134._drive, somebody of a street scene stepping aside or back. a: life134's record; mv: this frame's move, zero at rest
static func scene(a: Dictionary, mv: Vector3, dt: float) -> void:
	var ap: AnimationPlayer = a.e.it.get("ap")
	if ap == null or not is_instance_valid(ap) or dt <= 0.0: return
	var n: Node3D = a.n
	if mv == Vector3.ZERO:
		if not a.has("l1147"): return
		a.erase("l1147"); ap.speed_scale = a.l1147_s
		var back := n.create_tween(); back.tween_property(a.l1147_m, "rotation:y", a.l1147_m.get_meta("l1147_r"), 0.2)
		a.l1147_m.set_meta("l1147_tw", back)
		var c := String(a.e.it.get("clip", "idle"))
		if G1150.is_walk(ap.current_animation): ap.play(c if c != "" and ap.has_animation(c) else "idle", 0.25)
		return
	if not ap.has_animation(CLIP): return
	if not a.has("l1147"):
		if not (String(ap.current_animation) in STAND or ap.current_animation == "carry"): return      # sitting, ducking
		var m := n.get_child(0) as Node3D
		if m == null: return
		a.l1147 = {hips = 0.0}; a.l1147_m = m; a.l1147_s = absf(ap.speed_scale); stats.scene += 1
		if m.has_meta("l1147_tw") and (m.get_meta("l1147_tw") as Tween).is_valid(): m.get_meta("l1147_tw").kill()
		if not m.has_meta("l1147_r"): m.set_meta("l1147_r", m.rotation.y)
	_drive(a.l1147, ap, n.global_rotation.y, mv, mv.length() / dt, CL496.ref(n, CLIP, 3.0) * maxf(n.scale.x, 0.5), dt)
	(a.l1147_m as Node3D).rotation.y = float(a.l1147_m.get_meta("l1147_r")) + a.l1147.hips
