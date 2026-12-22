extends RefCounted
## anim55: Vesk's secondary motion and landing feel (visual only; `--no-anim55` switches it off).
## Sits on top of vesk_anim.gd and never touches velocity, timers, hitboxes or collision.
## - follow-through springs: the head and chest lag behind speeding up, stopping and turning, then settle
## - bank into turns from the sideways acceleration (on top of player.lean), so a curve leans like a bike
## - landing: an underdamped squash-and-rebound spring (subtle cartoon), a forward crouch of the spine that
##   scales with the impact (hard-landing recovery), and a small brace before touching down
## - idle: breathing, slow weight shift and a head tilt, faded out whenever he moves or a one-shot plays
## - run: a hip/shoulder counter-sway locked to the stride phase of the playing clip
## Hooks in player.gd: setup after apol, pose() after apol.bones_post, body_fx() after apol.body_post.

const O637 := preload("res://scripts/level/o637/o637.gd")
var p: CharacterBody3D
var skel: Skeleton3D
var bones := {}
var ok := false
# follow-through spring: x = sideways, y = forward/back (model frame), position + velocity
var sp := Vector2.ZERO
var sv := Vector2.ZERO
var prev_v := Vector3.ZERO
var prev_yaw := 0.0
var yaw_sp := 0.0           # lagging turn spring (head swings after the body turns)
var yaw_sv := 0.0
# landing spring (scale/crouch): negative = compressed
var ls := 0.0
var lv := 0.0
var crouch := 0.0           # 0..1 forward bend of the spine, set by the impact and eased out
var brace := 0.0            # 0..1 anticipation before touchdown
var bank := 0.0
var idle_w := 0.0
var t := 0.0
var was_grounded := true
var prev_vy := 0.0
var ray := PhysicsRayQueryParameters3D.new()
var ray_cd := 0.0
var floor_close := false

func setup(player: CharacterBody3D) -> void:
	p = player; skel = p.skel
	for b in ["pelvis", "spine", "chest", "neck", "head"]: bones[b] = skel.find_bone(b)
	prev_yaw = p.face_yaw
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

func _step(dt: float) -> void:
	t += dt
	var v: Vector3 = p.velocity
	var yaw: float = p.face_yaw
	var right := Vector3(-cos(yaw), 0, sin(yaw)); var fwd := Vector3(sin(yaw), 0, cos(yaw))
	var dv := (v - prev_v); dv.y = 0.0
	if dv.length() > 4.0: dv = dv.normalized() * 4.0   # ignore teleports and knockback spikes
	prev_v = v
	var h := minf(dt, 0.05)
	# acceleration kicks the spring; the spring settles with a little overshoot
	sv += Vector2(dv.dot(right), dv.dot(fwd)) * -2.2
	var k := 140.0; var c := 11.0
	sv += (-k * sp - c * sv) * h
	sp += sv * h
	sp = sp.limit_length(0.6)
	var dyaw := angle_difference(prev_yaw, yaw); prev_yaw = yaw
	yaw_sv += clampf(dyaw, -0.5, 0.5) * -14.0
	yaw_sv += (-110.0 * yaw_sp - 9.0 * yaw_sv) * h
	yaw_sp = clampf(yaw_sp + yaw_sv * h, -0.6, 0.6)
	# bank from sideways acceleration while running on the ground
	var grounded: bool = p.grounded
	var lat := 0.0
	if grounded and not p.riding and p.swing_hook == null and p.dash_t <= 0.0:
		lat = clampf(-dv.dot(right) * 0.5 / maxf(h, 0.001) * 0.012, -0.2, 0.2) * clampf(Vector2(v.x, v.z).length() / 6.0, 0.0, 1.0)
	bank = lerpf(bank, lat, 1.0 - exp(-9.0 * dt))
	# landing
	var vy: float = v.y
	if grounded and not was_grounded and prev_vy < -3.0:
		var hit := clampf(-prev_vy / 18.0, 0.1, 1.0)
		lv += -hit * 9.0
		crouch = maxf(crouch, hit)
	was_grounded = grounded
	prev_vy = vy
	lv += (-170.0 * ls - 12.0 * lv) * h
	ls = clampf(ls + lv * h, -0.35, 0.25)
	crouch = maxf(0.0, crouch - dt * (1.6 if crouch > 0.6 else 2.4))
	# brace: a short ray down while falling fast
	var want_brace := 0.0
	ray_cd -= dt
	if not grounded and vy < -5.0 and not p.riding and p.swing_hook == null:
		if ray_cd <= 0.0:
			ray_cd = 0.05
			ray.from = p.global_position + Vector3(0, 0.3, 0); ray.to = ray.from + Vector3(0, -1.6, 0)
			ray.collision_mask = p.collision_mask; ray.exclude = [p.get_rid()]
			floor_close = not p.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
		if floor_close: want_brace = 1.0
	else: floor_close = false
	brace = lerpf(brace, want_brace, 1.0 - exp(-14.0 * dt))
	# idle weight
	var still: bool = grounded and Vector2(v.x, v.z).length() < 0.4 and p.melee_t <= 0.0 and p.aim_hold <= 0.0 and p.dash_t <= 0.0 and not p.sliding
	if p.get("apol") != null and p.apol.get("shot") != "": still = false
	idle_w = lerpf(idle_w, 1.0 if still else 0.0, 1.0 - exp(-3.0 * dt))

## after the clip and the aim lean: follow-through, crouch, idle life, stride sway (before the gun arm is posed)
func pose(dt: float) -> void:
	if not ok: return
	_step(dt)
	var aiming: bool = p.aim_hold > 0.0
	var sw := 0.55 if aiming else 1.0   # keep the aim steady
	# head and neck lag behind the body
	_turn("head", Vector3.RIGHT, sp.y * 0.55 * sw + brace * -0.08)
	_turn("neck", Vector3.RIGHT, sp.y * 0.3 * sw)
	_turn("head", Vector3.BACK, sp.x * 0.5 * sw)
	_turn("neck", Vector3.UP, yaw_sp * 0.3 * sw)
	_turn("head", Vector3.UP, yaw_sp * 0.4 * sw)
	# chest takes a softer version of the same lag
	_turn("chest", Vector3.RIGHT, sp.y * 0.18 * sw)
	if not aiming: _turn("chest", Vector3.BACK, sp.x * 0.2 + bank * 0.35)
	# landing: the spine folds forward on impact and recovers; a small brace before touchdown
	var fold := crouch * 0.38 + clampf(-ls, 0.0, 0.35) * 0.5
	if fold > 0.003:
		_turn("pelvis", Vector3.RIGHT, fold * 0.45)
		_turn("spine", Vector3.RIGHT, fold * 0.35)
		_turn("chest", Vector3.RIGHT, fold * 0.25)
	# idle: breath, weight shift, head tilt
	if idle_w > 0.01:
		var br := sin(t * 1.9) * 0.014 * idle_w
		_turn("chest", Vector3.RIGHT, br)
		_turn("pelvis", Vector3.BACK, sin(t * 0.45) * 0.035 * idle_w)
		_turn("spine", Vector3.BACK, -sin(t * 0.45) * 0.03 * idle_w)
		_turn("head", Vector3.BACK, sin(t * 0.31 + 1.0) * 0.04 * idle_w)
		_turn("head", Vector3.UP, sin(t * 0.23) * 0.06 * idle_w * (0.0 if aiming else 1.0))
	# run: counter-sway locked to the stride
	if p.grounded and p.get("apol") != null and p.cur_anim == "run" and p.anim.current_animation == "run":
		var a: Animation = p.anim.get_animation("run")
		var ph: float = p.anim.current_animation_position / a.length
		var amt: float = clampf(Vector2(p.velocity.x, p.velocity.z).length() / 8.0, 0.0, 1.0)
		_turn("pelvis", Vector3.BACK, sin(ph * TAU * 2.0) * 0.035 * amt)
		_turn("chest", Vector3.BACK, -sin(ph * TAU * 2.0) * 0.03 * amt)
		_turn("head", Vector3.BACK, sin(ph * TAU * 2.0) * 0.02 * amt)

## after the body scale and lean: landing squash-and-rebound, banking into turns
func body_fx(_dt: float) -> void:
	if not ok: return
	var b: Node3D = p.body
	var s := ls * 0.5 - brace * 0.03
	b.scale = Vector3(b.scale.x * (1.0 - s * 0.5), b.scale.y * (1.0 + s), b.scale.z * (1.0 - s * 0.5))
	if p.grounded and not p.riding:
		b.rotation.z += bank * 0.6
