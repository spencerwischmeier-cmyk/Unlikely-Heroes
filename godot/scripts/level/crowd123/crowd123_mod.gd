extends SkeletonModifier3D
## crowd123: the posture cap that sits on top of everything else on one citizen (the clip, life107's lean). Applied last.
## The base clips bend the body a lot (the sprint "run" clip pitches hips-to-head 0.9-1.0 rad forward and rolls it ~0.5-0.85
## sideways on every species, "idle" rolls up to 0.2). Each frame this reads the pose as it stands, measures the hips-to-head
## line (forward pitch and side roll about the skeleton's own axes) and, only when it is past the caps, turns the middle spine bone
## back just enough (a bone life107 does not use). A pose inside the caps is not touched. Costs one bone and a few vector operations.

var ok := false
var fwd := Vector3(0, 0, 1)
var up := Vector3.UP
var side := Vector3.RIGHT
var hips := -1
var spine := -1
var spine2 := -1
var head := -1
var _orig: Array = [Quaternion.IDENTITY, Quaternion.IDENTITY]
var _wr: Array = [Quaternion(0, 0, 0, 2.0), Quaternion(0, 0, 0, 2.0)]

# written by the director (radians)
var pitch_max := 0.4
var pitch_min := -0.2
var roll_max := 0.1
# read by tests
var pitch := 0.0
var roll := 0.0
var fixed := 0.0
var probe := false          # tests: measure the pose again after the cap (post_pitch / post_roll)
var post_pitch := 0.0
var post_roll := 0.0

func setup() -> bool:
	var sk := get_skeleton()
	if sk == null: return false
	hips = sk.find_bone("Hips"); head = sk.find_bone("Head"); spine = sk.find_bone("Spine01"); spine2 = -1       # (the middle of the spine: life107 writes the two bones either side, so the two never share a bone)
	if hips < 0 or head < 0 or spine < 0: return false
	up = (sk.get_bone_global_rest(head).origin - sk.get_bone_global_rest(hips).origin).normalized()
	var f := sk.find_bone("LeftFoot"); var tb := sk.find_bone("LeftToeBase")
	var fw := Vector3.ZERO
	if f >= 0 and tb >= 0: fw = sk.get_bone_global_rest(tb).origin - sk.get_bone_global_rest(f).origin
	fw -= up * fw.dot(up)
	if fw.length() < 0.001: return false
	fwd = fw.normalized()
	side = up.cross(fwd).normalized()
	ok = true
	return true

func _process_modification() -> void:
	_cap()
	if probe and ok:
		var sk := get_skeleton()
		var v := (sk.get_bone_global_pose(head).origin - sk.get_bone_global_pose(hips).origin).normalized()
		post_pitch = atan2(v.dot(fwd), v.dot(up)); post_roll = atan2(v.dot(side), v.dot(up))

func _cap() -> void:
	if not ok: return
	var sk := get_skeleton()
	if sk == null: return
	# the pose the clip (and life107, which sits before this) left; undo our own write of last frame first
	_restore(sk, 0); _restore(sk, 1)
	fixed = 0.0
	for pass_ in 3:       # (the spine pivots sit above the hips, so one turn corrects only part of the arc: up to three short passes)
		var v := (sk.get_bone_global_pose(head).origin - sk.get_bone_global_pose(hips).origin).normalized()
		var vu := v.dot(up)
		if vu < 0.05: return              # (a head below the hips: a cower or a fall, nothing sane to cap)
		var pi_ := atan2(v.dot(fwd), vu); var ro := atan2(v.dot(side), vu)
		if pass_ == 0: pitch = pi_; roll = ro
		var p := clampf(pi_, pitch_min, pitch_max)
		var r := clampf(ro, -roll_max, roll_max)
		if absf(p - pi_) + absf(r - ro) < 0.004: return
		if pass_ == 0: fixed = absf(p - pi_) + absf(r - ro)
		var q := Quaternion(v, (up + fwd * tan(p) + side * tan(r)).normalized())
		if spine2 >= 0:
			_apply(sk, 0, Quaternion.IDENTITY.slerp(q, 0.6), pass_ == 0)
			_apply(sk, 1, Quaternion.IDENTITY.slerp(q, 0.55), pass_ == 0)
		else:
			_apply(sk, 0, Quaternion.IDENTITY.slerp(q, 1.1), pass_ == 0)

## `r` is a rotation in skeleton space about the bone's own origin, laid on the pose the bone has now
func _apply(sk: Skeleton3D, slot: int, r: Quaternion, first: bool) -> void:
	var b := spine if slot == 0 else spine2
	var cur := sk.get_bone_pose_rotation(b)
	if first: _orig[slot] = cur
	var par := sk.get_bone_parent(b)
	var g := sk.get_bone_global_pose(par).basis.orthonormalized() if par >= 0 else Basis.IDENTITY
	var qn: Quaternion = (g.inverse() * Basis(r) * g).get_rotation_quaternion() * cur
	_wr[slot] = qn
	sk.set_bone_pose_rotation(b, qn)

## when the clip has not written a new pose since our last write (a paused player), put the clip's pose back first
func _restore(sk: Skeleton3D, slot: int) -> void:
	var b := spine if slot == 0 else spine2
	if b < 0: return
	var w: Quaternion = _wr[slot]
	if w.w > 1.5: return
	if sk.get_bone_pose_rotation(b).is_equal_approx(w): sk.set_bone_pose_rotation(b, _orig[slot])
	_wr[slot] = Quaternion(0, 0, 0, 2.0)
