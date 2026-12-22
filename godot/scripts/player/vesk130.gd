extends RefCounted
## vesk130 (`--no-vesk130` = off): Vesk's ground movement made fluid. Purely visual layers on top of anim55 / anim108 /
## vesk_anim: it never touches velocity, speeds, acceleration, jumping or any timer (control stays as responsive as before).
## - turn: the model's yaw trails the heading on a spring (eases IN as well as out, so a 90 or 180 degree turn sweeps instead of
##   snapping); the torso and head turn ahead of the hips to cover the lag. Off while aiming (the gun must stay on the crosshair)
## - body pitch spring: speeding up / slowing down kicks an underdamped spring, so a start leans in and a hard stop rocks back,
##   overshoots forward a little and settles; a sharp reversal plants (dip) and pushes off with a forward kick afterwards
## - slopes and stairs: a share of the floor tilt leans the body along the climb (smoothed, so steps do not flutter it)
## - stride: the run / walk clip rate is low-passed, so it follows speed without twitching (no foot skating on starts and stops)
## - aiming on the move: the chest sways against the hips with the stride and the shoulders ease into strafe changes
## Hooks: player.gd (setup, pose after anim55.pose, body_fx after anim55.body_fx), vesk_anim.gd (stride rate).

const O637 := preload("res://scripts/level/o637/o637.gd")
static var off := OS.get_cmdline_user_args().has("--no-vesk130")

var p: CharacterBody3D
var skel: Skeleton3D
var bones := {}
var ok := false
# turn lag: shown yaw = face_yaw + lag
var lag := 0.0
var lag_v := 0.0
var prev_face := 0.0
# body pitch spring (forward lean positive, same sense as player.acc_lean)
var ps := 0.0
var pv := 0.0
var prev_speed := 0.0
var prev_skid := 0.0
var plant := 0.0            # 1 -> 0 over a reversal plant
var slope := 0.0
var sway_w := 0.0
var rs := 1.0               # smoothed stride rate
var rs_clip := ""

func setup(player: CharacterBody3D) -> void:
	if off: return
	p = player; skel = p.skel
	for b in ["pelvis", "spine0", "spine", "chest", "neck", "head"]: bones[b] = skel.find_bone(b)
	prev_face = p.face_yaw
	ok = true

func _turn(b: String, axis: Vector3, ang: float) -> void:
	var i: int = bones.get(b, -1)
	if i < 0 or absf(ang) < 0.0005: return
	if O637.ON:      # o637: (vector * basis = the inverse of a pure turn)
		var ax2 := (axis * skel.get_bone_global_pose(i).basis).normalized()
		if O637.CHECK: O637.note("turn", 0.0, rad_to_deg(ax2.angle_to((skel.get_bone_global_pose(i).basis.orthonormalized().inverse() * axis).normalized())) * absf(ang))
		skel.set_bone_pose_rotation(i, skel.get_bone_pose_rotation(i) * Quaternion(ax2, ang))
		return
	var gb := skel.get_bone_global_pose(i).basis.orthonormalized()
	var ax := (gb.inverse() * axis).normalized()
	skel.set_bone_pose_rotation(i, skel.get_bone_pose_rotation(i) * Quaternion(ax, ang))

## true while the layers may act (plain ground movement, not a flourish)
func _free() -> bool:
	return p.grounded and not p.riding and p.swing_hook == null and p.dash_t <= 0.0 and not p.sliding and p.melee_t <= 0.0 \
		and p.spin_t <= 0.0 and p.vault_dur <= 0.0 and p.hurt_t <= 0.0

## the stride rate for the playing locomotion clip, low-passed (a new clip starts at its own rate)
func rate(r: float, clip: String, dt: float) -> float:
	if not ok: return r
	if clip != rs_clip or p.cur_anim != clip: rs = r; rs_clip = clip
	else: rs = lerpf(rs, r, 1.0 - exp(-9.0 * dt))
	return rs

var _stepped := false
func _step(dt: float) -> void:
	var h := minf(dt, 0.05)
	var free := _free()
	var aiming: bool = p.aim_hold > 0.0
	var hv := Vector2(p.velocity.x, p.velocity.z)
	var speed := hv.length()
	# --- turn lag: the heading change is not shown at once, the model catches up on a spring
	var dy := angle_difference(prev_face, p.face_yaw); prev_face = p.face_yaw
	var w := 17.0
	if aiming or not free or p.get("twirl_on") == true: w = 48.0
	if absf(dy) > 1.0: dy = 0.0   # a teleport / set-outright turn is handled by yaw_pop in the player
	lag = clampf(lag - dy, -1.5, 1.5)
	lag_v += (-w * w * lag - 2.0 * w * lag_v) * h
	lag += lag_v * h
	if not free and not aiming: lag *= exp(-14.0 * dt)
	# --- pitch spring from speeding up / slowing down along the heading
	var dsp := speed - prev_speed; prev_speed = speed
	if free: pv += clampf(dsp, -3.0, 3.0) * 0.13
	# plant on a reversal, then push off
	var sk: float = p.skid_t
	if sk > 0.26 and prev_skid <= 0.26: plant = 1.0
	if prev_skid > 0.1 and sk <= 0.1 and free: pv += 0.9; plant = 0.0
	prev_skid = sk
	plant = maxf(0.0, plant - dt * 0.8)
	pv += (-110.0 * ps - 8.0 * pv) * h
	ps = clampf(ps + pv * h, -0.22, 0.22)
	if not free: ps = lerpf(ps, 0.0, 1.0 - exp(-12.0 * dt)); pv *= exp(-12.0 * dt)
	# --- slope: a share of the floor tilt along the heading
	var want := 0.0
	if free and speed > 1.0 and p.is_on_floor():
		var n: Vector3 = p.get_floor_normal()
		var fwd := Vector3(sin(p.face_yaw), 0, cos(p.face_yaw))
		want = clampf(-n.dot(fwd) * 0.7, -0.25, 0.3)
	slope = lerpf(slope, want, 1.0 - exp(-6.0 * dt))
	sway_w = lerpf(sway_w, 1.0 if (aiming and free and speed > 1.5) else 0.0, 1.0 - exp(-8.0 * dt))

## after anim55.pose and before the gun arm: torso and head lead the lagging hips; chest sway while aiming on the move
func pose(dt: float) -> void:
	if not ok: return
	_step(dt); _stepped = true
	if absf(lag) > 0.004:
		# the model shows face_yaw + lag; turn the upper body back toward the heading (head first)
		_turn("spine0", Vector3.UP, -lag * 0.1)
		_turn("spine", Vector3.UP, -lag * 0.2)
		_turn("chest", Vector3.UP, -lag * 0.3)
		_turn("neck", Vector3.UP, -lag * 0.15)
		_turn("head", Vector3.UP, -lag * 0.15)
	# a plant: the hips drop and the chest folds a touch
	var pl := plant * smoothstep(0.0, 0.25, 1.0 - plant + 0.05) * 0.0
	if plant > 0.0:
		var k := sin(clampf(plant, 0.0, 1.0) * PI) * 0.16
		_turn("pelvis", Vector3.RIGHT, k * 0.5); _turn("spine", Vector3.RIGHT, k * 0.4); _turn("chest", Vector3.RIGHT, k * 0.3 + pl)
	if sway_w > 0.01 and p.anim.current_animation in ["run", "m/walk"]:
		var a: Animation = p.anim.get_animation(p.anim.current_animation)
		var ph: float = p.anim.current_animation_position / a.length
		var amt := clampf(Vector2(p.velocity.x, p.velocity.z).length() / 8.0, 0.0, 1.0) * sway_w
		_turn("spine", Vector3.BACK, sin(ph * TAU * 2.0 + 0.6) * 0.05 * amt)
		_turn("chest", Vector3.BACK, sin(ph * TAU * 2.0 + 0.6) * 0.05 * amt)
		_turn("chest", Vector3.UP, sin(ph * TAU) * 0.05 * amt)
		_turn("chest", Vector3.RIGHT, -absf(sin(ph * TAU * 2.0)) * 0.03 * amt)

## after the body scale / lean: the trailing yaw, the pitch spring, the slope tilt, a squash on the plant
func body_fx(_dt: float) -> void:
	if not ok or not _stepped: return
	p.model.rotation.y += lag
	var b: Node3D = p.body
	b.rotation.x += ps + slope
	if plant > 0.0:
		var k := sin(clampf(plant, 0.0, 1.0) * PI) * 0.05
		b.scale = Vector3(b.scale.x * (1.0 + k * 0.5), b.scale.y * (1.0 - k), b.scale.z * (1.0 + k * 0.5))
