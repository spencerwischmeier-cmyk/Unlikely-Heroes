extends RefCounted
## Vesk's animation polish (2026-11-29): makes him move like a lively cartoon character instead of
## swapping clips. Purely visual: it only picks clips and poses bones/the body mesh, never touches
## velocity, timers or hitboxes. `--no-anim-polish` puts back the old clip picking to compare.
## - walk <-> run by speed with hysteresis, each played at a speed-matched rate, and switches that keep
##   the stride: the new clip starts with the same foot forward (phases measured by tools/vesk_clip_info.gd)
## - extra clips retargeted from Meshy onto his skeleton (models/vesk_moves.res, tools/retarget_vesk.gd):
##   walk, sudden stop / skid, slide, hit react, two wrench swings for the combo, idle look-around and a
##   catch-your-breath after a long run
## - procedural layers: head turns toward what he aims at / the nearest bot / a swing hook, stretch on
##   take-off and a softer squash on small landings, a twirl off wall kicks, a barrel roll on rail hops,
##   a tuck flip on perfect landings, and the hips turn toward where he runs while strafing (the chest keeps
##   facing the aim, so the gun arm still points at the crosshair)

const O637 := preload("res://scripts/level/o637/o637.gd")
const F1157 := preload("res://scripts/level/f1157/f1157.gd")
const A108 := preload("res://scripts/player/anim108.gd")
const V278 := preload("res://scripts/level/vesk278/vesk278.gd")
const VI441 := preload("res://scripts/level/vidle441/vidle441.gd")
const VH448 := preload("res://scripts/level/vhit448/vhit448.gd")
var LIB: String = preload("res://scripts/hero_pick.gd").moves()
# left-foot-forward phase (0..1 of the loop) of each locomotion clip, so walk <-> run switches keep the stride
const PHASE := { "run": 0.033, "m/walk": 0.267 }
const WALK_1X := 5.6        # game speed (m/s) the walk clip matches at 1x (the run clip matches 8.4)
const RUN_1X := 8.4
const TO_RUN := 4.6         # walk -> run above this speed, run -> walk below TO_WALK
const TO_WALK := 3.8

var p: CharacterBody3D
var anim: AnimationPlayer
var skel: Skeleton3D
var ok := false             # the move library loaded
var shot := ""              # a one-shot clip playing over the normal pick (stop, hit, look, breath)
var shot_t := 0.0
var idle_t := 0.0
var fidget_at := 9.0
var run_t := 0.0            # time spent running (a long run ends in catching his breath)
var breath_cd := 0.0
var prev_speed := 0.0
var prev_vy := 0.0
var was_grounded := true
var was_riding := false
var prev_kick := Vector3.ZERO
var prev_hurt := 0.0
var prev_land_age := 9.0
var stretch := 0.0
var squash := 0.0
var twirl := 0.0            # 1 -> 0 over a wall-kick twirl
var twirl_dir := 1.0
var roll := 0.0             # 1 -> 0 over a rail-hop barrel roll
var roll_dir := 1.0
var tuck := 0.0             # 1 -> 0 over a perfect-landing flip
var look_yaw := 0.0
var look_pitch := 0.0
var look_target: Node3D = null
var look_scan := 0.0
var hip_yaw := 0.0          # strafing: hips toward the run direction, chest counter-turned
var melee_clip := "melee"
var bones := {}
var a118 := preload("res://scripts/player/anim118.gd").new()   # soft airborne pose (`--no-anim118`)

func setup(player: CharacterBody3D) -> void:
	p = player
	a118.setup(p)
	anim = p.anim; skel = p.skel
	if not ResourceLoader.exists(LIB): return
	var lib: AnimationLibrary = load(LIB)
	if lib == null: return
	anim.add_animation_library("m", lib)
	for n in ["walk", "slide"]:
		if lib.has_animation(n): lib.get_animation(n).loop_mode = Animation.LOOP_LINEAR if n == "walk" else Animation.LOOP_NONE
	for b in ["neck", "head", "pelvis", "spine0", "spine", "chest"]: bones[b] = skel.find_bone(b)
	ok = true

## the wrench combo: a forehand, a backhand, then the old spinning hammer finisher
func melee_start(combo: int) -> void:
	melee_clip = "melee"
	var from := 0.0
	if ok and combo == 1: melee_clip = "m/slash_r"; from = 0.15
	elif ok and combo == 2: melee_clip = "m/slash_l"; from = 0.3
	anim.play(melee_clip, A108.fb(p.cur_anim, melee_clip, 0.04 * (melee_rate() if F1157.ON else 1.0))); anim.seek(from, true); p.cur_anim = melee_clip
	shot = ""

func melee_rate() -> float:
	return 2.3 if melee_clip != "melee" else 3.0

## plays a clip; a switch between locomotion loops starts the new one at the same foot phase
func _go(n: String, blend: float, spd := 1.0) -> void:
	anim.speed_scale = spd
	if n == p.cur_anim: return
	var from := -1.0
	if PHASE.has(n) and PHASE.has(p.cur_anim) and anim.current_animation == p.cur_anim:
		var a0 := anim.get_animation(p.cur_anim)
		var ph := fposmod(anim.current_animation_position / a0.length - PHASE[p.cur_anim] + PHASE[n], 1.0)
		from = ph * anim.get_animation(n).length
	elif PHASE.has(n) and not PHASE.has(p.cur_anim):
		# starting to move: begin just before the lead foot pushes off, not mid-stride
		from = fposmod(PHASE[n] + 0.35, 1.0) * anim.get_animation(n).length
		var ph495: float = p.m495.start_phase(n)   # move495: a run out of a landing starts as the leading foot meets the floor
		if ph495 >= 0.0: from = ph495 * anim.get_animation(n).length
	blend = A108.fb(p.cur_anim, n, blend)
	p.cur_anim = n
	anim.play(n, blend)
	if from >= 0.0: anim.seek(from, false)

func _shot(n: String, t: float, blend := 0.1, spd := 1.0, from := 0.0) -> void:
	shot = n; shot_t = t
	anim.speed_scale = spd
	blend = A108.fb(p.cur_anim, n, blend)
	p.cur_anim = n
	anim.play(n, blend); anim.seek(from, false)

## picks Vesk's clip for this frame (replaces the old pick in player._animate)
func pick(dt: float) -> void:
	var speed := Vector2(p.velocity.x, p.velocity.z).length()
	var vy: float = p.velocity.y
	var grounded: bool = p.grounded
	var dashing: bool = p.dash_t > 0.0 or p.long_jump
	var stick := Input.get_vector("move_left", "move_right", "move_back", "move_forward").length()
	a118.track()
	_events(dt, speed, vy, grounded)
	shot_t -= dt
	if shot != "" and (shot_t <= 0.0 or not grounded or p.melee_t > 0.0 or p.dash_t > 0.0 or p.sliding or p.riding or p.swing_hook
			or (shot != "m/stop" and shot != "m/hit" and (stick > 0.3 or p.aim_hold > 0.0))
			or (shot == "m/stop" and p.skid_t <= 0.0 and speed > prev_speed + 0.2) or (shot == "m/hit" and speed > 3.0)):
		shot = ""
	if grounded and not p.riding and speed > 6.0 and p.dash_t <= 0.0: run_t += dt
	elif speed < 1.0: run_t = maxf(0.0, run_t - dt * 0.5)
	breath_cd -= dt
	if p.melee_t > 0.0: p._play(melee_clip, 0.06, melee_rate())
	elif p.vault_dur > 0.0: p._play("jump", 0.06, 1.5)
	elif p.swing_hook: p._play("swing", 0.12)
	elif p.riding: p._play("grind", 0.15)
	elif dashing and not grounded and preload("res://scripts/level/swing497/swing497.gd").preland(p, vy): pass   # swing497: swing-landing pose before touchdown
	elif dashing and not grounded: p._play("dash", 0.08)
	elif p.sliding and ok: p._play("m/slide", 0.1, 1.0)
	elif p.dash_t > 0.0 or p.sliding: p._play("dash", 0.05)
	elif not grounded and V278.preland(p, vy): pass   # vesk278: the landing pose starts just before touchdown
	elif not grounded and ok and p.m495.preland(vy):   # move495: landing into a run, the stride starts just before touchdown
		var w495 := speed < TO_WALK
		_go("m/walk" if w495 else "run", 0.1, p.m495.rate(1.0, "m/walk" if w495 else "run", speed))
	elif not grounded:
		if p.jumps == 2 and vy < 0.0 and Input.is_action_pressed("jump"): p._play("glide", 0.2)
		# the jump clip runs a touch faster on big launches so the tuck reads before the peak
		elif vy > 1.0: p._play("jump", 0.08, clampf(vy / 9.4, 0.85, 1.35))
		else: a118.pick_air(vy, prev_vy)   # anim118: soft airborne pose on short drops, the dive after a real one
	elif shot != "": pass   # a one-shot is playing (stop, hit, look-around, breath)
	elif p.land_play > 0.0: p._play("land", 0.05)
	elif speed > 0.6:
		idle_t = 0.0
		var walk := speed < (TO_RUN if p.cur_anim == "m/walk" else TO_WALK) and ok
		var aiming: bool = p.aim_hold > 0.0
		var fwd := Vector2(sin(p.face_yaw), cos(p.face_yaw))
		var back := aiming and Vector2(p.velocity.x, p.velocity.z).dot(fwd) < -0.35 * speed
		# (feel18: the run clip may slow to 0.5x, so a half-stick run after a full one doesn't skate)
		var rate := clampf(speed / WALK_1X, 0.55, 1.35) if walk else clampf(speed / RUN_1X, 0.5 if p._feel else 0.75, 1.7)
		rate = p.m495.rate(rate, "m/walk" if walk else "run", speed)   # move495: cadence his legs can really keep at this speed
		if p.v130: rate = p.v130.rate(rate, "m/walk" if walk else "run", dt)   # vesk130: smoothed stride rate
		_go("m/walk" if walk else "run", 0.2, -rate if back else rate)
	else:
		idle_t += dt
		if VI441.ON and ok: VI441.idle_pick(self, dt)   # vidle441: a variation every 5-9 s, breath after a fight
		elif ok and idle_t > fidget_at and p.aim_hold <= 0.0:
			idle_t = 0.0; fidget_at = randf_range(14.0, 22.0)
			_shot("m/look", anim.get_animation("m/look").length - 0.3, 0.4)
		else: _go("idle", 0.25 if p.cur_anim != "m/stop" else 0.35)
	prev_speed = speed

## one-off moments that start a one-shot clip or a procedural flourish
func _events(dt: float, speed: float, vy: float, grounded: bool) -> void:
	var stick := Input.get_vector("move_left", "move_right", "move_back", "move_forward").length()
	# sudden stop from a run: dig the heels in, then settle (a long run ends in catching his breath)
	if ok and grounded and not p.riding and shot == "" and p.melee_t <= 0.0 and p.dash_t <= 0.0 and not p.sliding \
			and prev_speed > 6.5 and stick < 0.2 and speed < prev_speed - 0.5 and p.aim_hold <= 0.0:
		if run_t > 5.0 and breath_cd <= 0.0:
			_shot("m/stop", 0.5, 0.1, 1.5)
			breath_cd = 30.0; run_t = 0.0
			shot_t = 0.45   # the breath follows once the stop settles (see below)
			set_meta("breath_next", true)
		else:
			_shot("m/stop", 0.55, 0.1, 1.5)
	if shot == "" and has_meta("breath_next"):
		remove_meta("breath_next")
		if grounded and stick < 0.3 and speed < 1.0: _shot("m/breath", 2.6, 0.25)
	# skid through a sharp reversal: lean back into the heels for its duration
	if ok and p.skid_t > 0.26 and grounded and shot != "m/stop": _shot("m/stop", 0.26, 0.08, 1.6, 0.05)
	# hit react: a real flinch when standing, the procedural one while moving
	if p.hurt_t > prev_hurt + 0.1 and ok and grounded and speed < 3.0 and p.melee_t <= 0.0 and p.dash_t <= 0.0 and (not VH448.ON or VH448.clip_ok(p)):   # vhit448: no hit clip while aiming / locked
		_shot("m/hit", 0.55, 0.06, 1.7)
	prev_hurt = p.hurt_t
	# take-off stretch (bigger for the jetpack double jump)
	if was_grounded and not grounded and vy > 3.0: stretch = 1.0
	if p.jumps == 2 and p.jet_t > 0.3: stretch = maxf(stretch, 1.2)
	# softer squash on small landings (big ones already squash through land_t)
	if grounded and not was_grounded and prev_vy < -3.0 and p.land_t <= 0.0: squash = clampf(-prev_vy / 12.0, 0.25, 0.6)
	# wall kick: a quick twirl as he springs off
	if p.kick_n != prev_kick and p.kick_n != Vector3.ZERO:
		twirl = 1.0; stretch = 1.0
		var side := Vector3(cos(p.face_yaw), 0, -sin(p.face_yaw))
		twirl_dir = 1.0 if p.velocity.dot(side) >= 0.0 else -1.0
	prev_kick = p.kick_n
	# rail hop: a barrel roll toward the next rail
	if was_riding and not p.riding and vy > 4.0:
		var right := Vector3(-cos(p.face_yaw), 0, sin(p.face_yaw))
		var side_v: float = p.velocity.dot(right)
		if absf(side_v) > 4.0: roll = 1.0; roll_dir = -signf(side_v)
	was_riding = p.riding
	# perfect landing (it resets land_age to 9 the moment it fires): a tuck flip
	if p.land_age > 8.9 and prev_land_age < 0.5 and not grounded: tuck = 1.0; stretch = 1.0
	prev_land_age = p.land_age
	was_grounded = grounded
	prev_vy = vy

## after the clip is applied: head look-at and the strafing hip turn (before the gun arm is posed)
func bones_post(dt: float) -> void:
	var aiming: bool = p.aim_hold > 0.0
	# --- look target: the aim point, else a nearby bot, else the hook he can grab
	look_scan -= dt
	if look_scan <= 0.0:
		look_scan = 0.25
		look_target = p.combat.nearest_target(p.global_position, 11.0) if p.combat and p.combat.has_method("nearest_target") else null
	var vi_t: Vector3 = VI441.idle_target(self, dt) if VI441.ON else Vector3.INF
	var tgt := Vector3.INF
	if aiming: tgt = p.aim_point
	elif look_target and is_instance_valid(look_target) and look_target.has_method("center"): tgt = look_target.center()
	elif vi_t != Vector3.INF and not (VI441.glancing() and p.hook_target): tgt = vi_t   # vidle441: Dodger talking, a citizen calling, a bot coming in, a glance
	elif p.hook_target: tgt = p.hook_target.global_position
	var want_y := 0.0; var want_p := 0.0
	var head_i: int = bones.get("head", -1)
	if tgt != Vector3.INF and head_i >= 0 and p.melee_t <= 0.0 and p.swing_hook == null:
		var hx := skel.global_transform * skel.get_bone_global_pose(head_i)
		var d: Vector3 = p.model.global_basis.inverse() * (tgt - hx.origin)
		var yaw := atan2(d.x, d.z)
		if absf(yaw) < 2.2:   # don't crane round to look straight behind
			want_y = clampf(yaw, -1.0, 1.0)
			want_p = clampf(atan2(d.y, Vector2(d.x, d.z).length()), -0.5, 0.45) * (0.3 if aiming else 1.0)
	var k := 1.0 - exp(-8.0 * dt)
	look_yaw = lerpf(look_yaw, want_y, k); look_pitch = lerpf(look_pitch, want_p, k)
	# --- strafing: turn the hips toward the run direction (up to ~50 deg), the spine turns back the same
	var hip_want := 0.0
	var hv := Vector2(p.velocity.x, p.velocity.z)
	if aiming and p.grounded and not p.riding and hv.length() > 1.5 and p.melee_t <= 0.0 and p.dash_t <= 0.0:
		var move_yaw := atan2(hv.x, hv.y)
		var diff := angle_difference(p.face_yaw, move_yaw)
		if absf(diff) > PI * 0.6: diff = angle_difference(p.face_yaw, move_yaw + PI)   # backpedalling: hips follow the reverse
		hip_want = clampf(diff, -0.9, 0.9)
	hip_yaw = lerpf(hip_yaw, hip_want, 1.0 - exp(-10.0 * dt))
	if absf(hip_yaw) > 0.01:
		_turn("pelvis", Vector3.UP, hip_yaw)
		for b in ["spine0", "spine", "chest"]: _turn(b, Vector3.UP, -hip_yaw / 3.0)
	if absf(look_yaw) > 0.005 or absf(look_pitch) > 0.005:
		_turn("neck", Vector3.UP, look_yaw * 0.4); _turn("head", Vector3.UP, look_yaw * 0.6)
		_turn("neck", Vector3.RIGHT, -look_pitch * 0.4); _turn("head", Vector3.RIGHT, -look_pitch * 0.6)
	VI441.pose(self, dt)   # vidle441: breath and weight sway under the idle clip
	if VH448.ON: VH448.bones(self, dt)   # vhit448: shoulder twist and dome jolt from a hit

## rotates a bone about a skeleton-space axis (expressed in the bone's own frame)
func _turn(b: String, axis: Vector3, ang: float) -> void:
	var i: int = bones.get(b, -1)
	if i < 0: return
	if O637.ON:      # o637: (vector * basis = the inverse of a pure turn)
		var ax2 := (axis * skel.get_bone_global_pose(i).basis).normalized()
		if O637.CHECK: O637.note("turn", 0.0, rad_to_deg(ax2.angle_to((skel.get_bone_global_pose(i).basis.orthonormalized().inverse() * axis).normalized())) * absf(ang))
		skel.set_bone_pose_rotation(i, skel.get_bone_pose_rotation(i) * Quaternion(ax2, ang))
		return
	var gb := skel.get_bone_global_pose(i).basis.orthonormalized()
	var ax := (gb.inverse() * axis).normalized()
	skel.set_bone_pose_rotation(i, skel.get_bone_pose_rotation(i) * Quaternion(ax, ang))

## after player._animate has set the body's lean/squash: stretch, twirl, roll and tuck on top
func body_post(dt: float) -> void:
	var b: Node3D = p.body
	stretch = maxf(0.0, stretch - dt * 4.5)
	squash = maxf(0.0, squash - dt * 5.0)
	var s := stretch * stretch * 0.12 - squash * 0.12
	b.scale = Vector3(b.scale.x * (1.0 - s * 0.5), b.scale.y * (1.0 + s), b.scale.z * (1.0 - s * 0.5))
	if p.grounded or p.riding or p.swing_hook: twirl = 0.0; roll = 0.0; tuck = 0.0
	twirl = maxf(0.0, twirl - dt / 0.45)
	roll = maxf(0.0, roll - dt / 0.5)
	tuck = maxf(0.0, tuck - dt / 0.5)
	var r := b.rotation
	var spin := false
	if twirl > 0.0: r.y += TAU * twirl_dir * smoothstep(1.0, 0.0, twirl); spin = true
	if roll > 0.0: r.z += TAU * roll_dir * smoothstep(1.0, 0.0, roll); spin = true
	if tuck > 0.0: r.x += TAU * smoothstep(1.0, 0.0, tuck); spin = true
	if spin:
		b.rotation = r
		var piv := Vector3(0, 0.85, 0)
		b.position = piv - Basis.from_euler(r) * piv
