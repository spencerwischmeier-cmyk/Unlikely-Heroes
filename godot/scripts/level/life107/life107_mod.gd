extends SkeletonModifier3D
## life107: the pose layer that sits on top of a citizen's animation (applied after the clip each frame, one per person that is near).
## The director (life107.gd) writes the numbers below; this adds them as small rotations about the skeleton's own up / forward /
## side axes, so one script suits every citizen rig: lean and bank when walking, a weight shift and breathing when standing, a
## head that turns toward what the person is looking at, a nod, and a forearm raised while talking.
## Cheap: five bones, no allocation beyond a few Basis values, and it is switched off (active = false) when the person is far.

const NAMES := ["Hips", "Spine02", "Spine", "neck", "Head", "RightArm", "RightForeArm", "LeftUpLeg", "RightUpLeg"]
enum { HIPS, SP1, SP2, NECK, HEAD, ARM, FORE, LEGL, LEGR }

const G652 := preload("res://scripts/level/g652/g652.gd")
var ok := false
var fwd := Vector3(0, 0, 1)
var up := Vector3.UP
var side := Vector3.RIGHT
var gest_sign := -1.0        # the way about `side` that swings the arm forward
var arm_sign := -1.0
var bone := PackedInt32Array([-1, -1, -1, -1, -1, -1, -1, -1, -1])
var _orig: Array = []
var _wr: Array = []

# written by the director every frame (radians)
var lean := 0.0              # pitch forward of the upper body
var bank := 0.0              # roll into a turn (+ leans toward `side`... see roll sign in _process_modification)
var sway := 0.0              # hips roll (weight shift), the spine counter-rolls
var gaze_yaw := 0.0          # head turn, + toward `side`
var gaze_pitch := 0.0        # + looks down
var tilt := 0.0              # head roll
var gest := 0.0              # 0..1 forearm raised (talking hand)
var twist := 0.0             # torso twist
var calm := 0.0              # closeup392: 0..1 of the clip's own head turn taken back out of the gaze (a "look" clip looks about while the head is held on Vesk)
var probe := false           # the test reads where the head ended up (azimuth about `up`, from forward toward `side`)
var probe_az := 0.0

func setup() -> bool:
	var sk := get_skeleton()
	if sk == null: return false
	for i in NAMES.size(): bone[i] = sk.find_bone(NAMES[i])
	if bone[HIPS] < 0 or bone[HEAD] < 0 or bone[SP1] < 0: return false
	var hp := sk.get_bone_global_rest(bone[HIPS]).origin
	var hd := sk.get_bone_global_rest(bone[HEAD]).origin
	up = (hd - hp).normalized()
	# forward: the way the feet point (toe minus foot), the sure thing on a rig whose axes are anybody's guess
	var f := sk.find_bone("LeftFoot"); var tb := sk.find_bone("LeftToeBase")
	var fw := Vector3.ZERO
	if sk.find_bone("headfront") >= 0 and not OS.get_cmdline_user_args().has("--no-closeup392"): fw = sk.get_bone_global_rest(sk.find_bone("headfront")).origin - hd   # closeup392: the face (the left foot splays 17-64 deg)
	if fw == Vector3.ZERO and f >= 0 and tb >= 0: fw = sk.get_bone_global_rest(tb).origin - sk.get_bone_global_rest(f).origin
	fw -= up * fw.dot(up)
	if fw.length() < 0.001:
		var hf := sk.find_bone("headfront")
		if hf >= 0: fw = sk.get_bone_global_rest(hf).origin - hd
		fw -= up * fw.dot(up)
	if fw.length() < 0.001: return false
	fwd = fw.normalized()
	side = up.cross(fwd).normalized()
	if bone[ARM] >= 0 and bone[FORE] >= 0:
		var hand := sk.find_bone("RightHand")
		var fo := sk.get_bone_global_rest(bone[FORE]).origin
		if hand >= 0:
			var rel := sk.get_bone_global_rest(hand).origin - fo
			gest_sign = -1.0 if (Basis(side, -0.9) * rel).dot(fwd) > (Basis(side, 0.9) * rel).dot(fwd) else 1.0
		var rel2 := fo - sk.get_bone_global_rest(bone[ARM]).origin
		arm_sign = -1.0 if (Basis(side, -0.5) * rel2).dot(fwd) > (Basis(side, 0.5) * rel2).dot(fwd) else 1.0
	for i in NAMES.size():
		_orig.append(Quaternion.IDENTITY); _wr.append(Quaternion(0, 0, 0, 2.0))   # (never equals a real pose)
	ok = true
	return true

func _process_modification() -> void:
	if not ok: return
	var sk := get_skeleton()
	if sk == null: return
	var hl := lean * 0.6
	var gy0 := gaze_yaw; if calm > 0.0: gaze_yaw = preload("res://scripts/level/closeup392/closeup392.gd").net_yaw(self, sk, bone[HEAD])   # closeup392: the clip's head turn counted in
	var s1 := lean - hl                                   # lean is spread over the pelvis-to-chest bones
	# hips: the weight shift (rolls about the forward axis)
	_apply(sk, HIPS, Basis(fwd, sway))
	if G652.ON: _apply(sk, LEGL, Basis(fwd, -sway)); _apply(sk, LEGR, Basis(fwd, -sway))      # g652: the feet stay where they stand
	_apply(sk, SP1, Basis(side, s1) * Basis(fwd, -bank - sway * 0.6) * Basis(up, twist * 0.5))
	_apply(sk, SP2, Basis(side, hl * 0.5) * Basis(fwd, -sway * 0.5) * Basis(up, twist * 0.5 + gaze_yaw * 0.2))
	_apply(sk, NECK, Basis(side, -lean * 0.5 + gaze_pitch * 0.3) * Basis(up, gaze_yaw * 0.3) * Basis(fwd, bank * 0.7))
	_apply(sk, HEAD, Basis(side, -lean * 0.4 + gaze_pitch * 0.7) * Basis(up, gaze_yaw * 0.5) * Basis(fwd, tilt + bank * 0.3))
	if gest > 0.01:
		_apply(sk, ARM, Basis(side, arm_sign * 0.35 * gest))
		_apply(sk, FORE, Basis(side, gest_sign * 1.15 * gest))
	else:
		_restore(sk, ARM); _restore(sk, FORE)
	gaze_yaw = gy0   # (closeup392)
	if probe:
		var hf := sk.find_bone("headfront")
		if hf >= 0:
			var a := sk.get_bone_global_pose(hf).origin - sk.get_bone_global_pose(bone[HEAD]).origin
			probe_az = atan2(a.dot(side), a.dot(fwd))

## `r` is a rotation in skeleton space about the bone's own origin; the pose is the clip's pose with it laid on top.
func _apply(sk: Skeleton3D, slot: int, r: Basis) -> void:
	var b: int = bone[slot]
	if b < 0: return
	var cur := sk.get_bone_pose_rotation(b)
	if not cur.is_equal_approx(_wr[slot]): _orig[slot] = cur        # the clip wrote a fresh pose: that is the one to work from
	var par := sk.get_bone_parent(b)
	var g := sk.get_bone_global_pose(par).basis.orthonormalized() if par >= 0 else Basis.IDENTITY
	var q: Quaternion = (g.inverse() * r * g).get_rotation_quaternion() * (_orig[slot] as Quaternion)
	_wr[slot] = q
	sk.set_bone_pose_rotation(b, q)

func _restore(sk: Skeleton3D, slot: int) -> void:
	var b: int = bone[slot]
	if b < 0: return
	var w: Quaternion = _wr[slot]
	if w.w > 1.5: return
	if sk.get_bone_pose_rotation(b).is_equal_approx(w): sk.set_bone_pose_rotation(b, _orig[slot])
	_wr[slot] = Quaternion(0, 0, 0, 2.0)
