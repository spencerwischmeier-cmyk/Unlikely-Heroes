extends SkeletonModifier3D
## anim349: one per near citizen (last modifier on the skeleton, after the clip and life107 / crowd123's pose layers).
## Watches each bone's rotation from one frame to the next; a jump that the clips themselves never make (more than
## JUMP x the fastest the current and last clip ever turn that much time, plus a few degrees) is a snap: a loop seam
## (carry / sneak / cower end far from where they start), a seek to another point of the clip (idle223 / repeat271 /
## life107 / crowd145 de-sync and phase seeks), a play() with no blend, a pose layer switching on or off. The pose
## just shown is held and eased into the new one over BLEND s, so the snap becomes a quick blend. Nothing else changes.
## Last on the skeleton (crowd123 keeps its layer just before it), so a pose layer's own jumps are caught too.
## It sits FIRST among the skeleton's modifiers, so it sees the clips only; the pose layers after it are faded by anim349.gd.

const BLEND := 0.16
const A349 := preload("res://scripts/level/anim349/anim349.gd")

var ap: AnimationPlayer
var info: Dictionary = {}    # clip name -> per bone, the fastest it turns in that clip, rad/s at 1x (anim349.gd fills it)
var last_r: Array = []       # pose shown last frame (rotations), [] = none yet
var last_p: Array = []
var cap_r: Array = []
var cap_p: Array = []
var w := 0.0
var t_us := 0
var last_fr := -1
var hit_fr := -1
var base_r: Array = []
var base_p: Array = []
var base_dt := 0.016
var cur_v := PackedFloat32Array()   # per bone, rad/s from the last frame to this one
var prev_v := PackedFloat32Array()  # the same a frame earlier
var t_chg := 0
var fr_us := 0
var moved := false
var cur_clip := ""
var last_clip := ""
var snaps := 0
var calls := 0
static var debug := OS.get_cmdline_user_args().has("--anim349-debug")
static var by := {}
static var cost := OS.get_cmdline_user_args().has("--anim349-cost")
static var cost_us := 0

func _process_modification() -> void:
	calls += 1
	if cost:
		var t0 := Time.get_ticks_usec()
		_mod()
		cost_us += Time.get_ticks_usec() - t0
	else: _mod()

func _mod() -> void:
	var sk := get_skeleton()
	if sk == null or ap == null or not is_instance_valid(ap): return
	var n := sk.get_bone_count()
	var fr := Engine.get_process_frames()
	var now := Time.get_ticks_usec()
	# the skeleton can update more than once a frame (a read of a bone forces an early update, before the clip has moved):
	# every update this frame is judged against what was drawn at the end of the last frame
	if fr != last_fr:
		var gone := t_us > 0 and now - t_us > 250000          # off for a while: nothing to compare
		if w > 0.0: w -= clampf((now - t_us) / 1000000.0, 0.0, 0.12) / BLEND
		base_dt = clampf((now - t_chg) / 1000000.0, 0.004, 0.2)   # since the pose last moved (far people move every other frame)
		if moved and cur_v.size() == n:
			var sw := prev_v; prev_v = cur_v; cur_v = sw
		if gone or prev_v.size() != n: prev_v.resize(n); prev_v.fill(0.0)
		if moved or gone or last_r.size() != n or base_r.size() != n:
			if gone or last_r.size() != n:
				base_r = []; base_p = []
			else:                                    # swap: last_r is written fresh at the end of every update
				var sr := base_r; base_r = last_r; last_r = sr
				var sp := base_p; base_p = last_p; last_p = sp
		if gone: w = 0.0
		t_us = now; fr_us = now; last_fr = fr; hit_fr = -1; moved = false
		last_clip = cur_clip; cur_clip = String(ap.current_animation)
	if last_r.size() != n: last_r.resize(n); last_p.resize(n)
	var recorded := false
	if base_r.size() == n and hit_fr != fr:
		var va: PackedFloat32Array = info.get(String(ap.current_animation), PackedFloat32Array())
		var vb: PackedFloat32Array = info.get(last_clip, PackedFloat32Array())
		var na := va.size() == n
		var nb := vb.size() == n
		# A349.jump_lim / is_jump, inlined (this runs for every near person every frame)
		var kk: float = A349.JUMP * base_dt * maxf(absf(ap.speed_scale), 1.0)
		var sl: float = A349.SLACK + A349.SLACK_RATE * base_dt
		var any := false
		var hit := -1
		if cur_v.size() != n: cur_v.resize(n)
		for i in n:
			var q := sk.get_bone_pose_rotation(i)
			last_r[i] = q; last_p[i] = sk.get_bone_pose_position(i)
			var a: float = (base_r[i] as Quaternion).angle_to(q)
			cur_v[i] = a / base_dt
			if a > 0.00001: any = true
			if hit < 0 and a > sl:
				var v := maxf(va[i] if na else 0.0, vb[i] if nb else 0.0)
				if a > kk * v + sl and a / base_dt > A349.SPIKE * prev_v[i] + A349.SPIKE_ADD: hit = i
		recorded = true
		if hit >= 0:
			cap_r = base_r.duplicate(); cap_p = base_p.duplicate(); w = 1.0; snaps += 1; hit_fr = fr
			if debug:
				var key := "%s>%s:%s" % [last_clip, String(ap.current_animation), sk.get_bone_name(hit)]
				by[key] = int(by.get(key, 0)) + 1
		if any and not moved: moved = true; t_chg = fr_us
	if w > 0.0 and cap_r.size() == n:
		var k := 1.0 - w
		k = k * k * (3.0 - 2.0 * k)
		for i in n:
			var q := (cap_r[i] as Quaternion).slerp(sk.get_bone_pose_rotation(i), k)
			var p := (cap_p[i] as Vector3).lerp(sk.get_bone_pose_position(i), k)
			sk.set_bone_pose_rotation(i, q); sk.set_bone_pose_position(i, p)
			last_r[i] = q; last_p[i] = p
		recorded = true
	if not recorded:
		for i in n:
			last_r[i] = sk.get_bone_pose_rotation(i); last_p[i] = sk.get_bone_pose_position(i)
