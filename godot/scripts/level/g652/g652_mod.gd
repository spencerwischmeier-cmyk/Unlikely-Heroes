extends SkeletonModifier3D
## g652: the pose layer of one person who is being turned or moved along while they stand (feet), or who holds a tool (marks).
## After life107's layer and before anim349's smoother.
##   feet    each foot stays where it is on the ground, at the angle it had. Once it is STEP_D or STEP_A off the place the
##           clip has for it, it steps there (one foot at a time, the worse one first). When the person has come to rest the
##           feet step home and the layer goes back to sleep.
##   marks   [left, right]: points on the tool the palms are held to
const STEP_D := 0.09            # m
const STEP_A := 0.38            # rad
const STEP_T := 0.24            # s
const LIFT := 0.055
const PALM := 0.07
static var us := 0
static var steps := 0

var who: Node3D
var ap: AnimationPlayer
var ankle: Array = [0.1, 0.1]
var marks: Array = []
var feet := false
var vel := Vector3.ZERO
var om := 0.0
var going := false
var calm_t := 0.0
var legs: Array = []            # per side [thigh, shin, foot]
var arms: Array = []
var ft: Array = []              # per side: {p: where it stands, yaw, k: 0..1 through a step or -1, p0, y0}
var fr := -1
var hips := -1
var dip := 0.0

func setup() -> bool:
	var sk := get_skeleton()
	hips = sk.find_bone("Hips")
	if hips < 0: return false
	for s in ["Left", "Right"]:
		legs.append([sk.find_bone(s + "UpLeg"), sk.find_bone(s + "Leg"), sk.find_bone(s + "Foot")])
		arms.append([sk.find_bone(s + "Arm"), sk.find_bone(s + "ForeArm"), sk.find_bone(s + "Hand")])
	for b in legs[0] + legs[1] + arms[0] + arms[1]: if b < 0: return false
	return true

func start() -> void:
	feet = true; ft.clear(); calm_t = 0.0; dip = 0.0
	active = true

func stop() -> void:
	feet = false; ft.clear()
	if marks.is_empty(): active = false

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or not is_instance_valid(who): return
	var t0 := Time.get_ticks_usec()
	if feet: _feet(sk)
	if not marks.is_empty(): _hands(sk)
	us += Time.get_ticks_usec() - t0

func _feet(sk: Skeleton3D) -> void:
	var x := sk.global_transform
	var inv := x.affine_inverse()
	var yaw := who.global_rotation.y
	var sc := who.global_basis.get_scale().y
	var new := fr != Engine.get_process_frames()
	fr = Engine.get_process_frames()
	var dt := get_process_delta_time() if new else 0.0
	var clip: Array = []                     # where the clip has them now
	for s in 2: clip.append(sk.get_bone_global_pose(legs[s][2]))
	if ft.is_empty():
		for s in 2: ft.append({p = x * (clip[s] as Transform3D).origin, yaw = yaw, k = -1.0, p0 = Vector3.ZERO, y0 = 0.0, off = 0.0})
	if new: calm_t = 0.0 if going else calm_t + dt
	var rest := calm_t > 0.15
	var worst := -1; var wv := 0.0; var up := false; var home := true
	for s in 2:
		var f: Dictionary = ft[s]
		var n: Vector3 = x * (clip[s] as Transform3D).origin
		# the clip itself lifts this foot (a hop, a stamp): the clip's own path, and it lands where that says
		if (n.y - who.global_position.y) > (float(ankle[s]) + 0.03) * sc and f.k < 0.0:
			f.p = n; f.yaw = yaw; continue
		if f.k >= 0.0:
			f.k = minf(float(f.k) + dt / STEP_T, 1.0)
			var k := smoothstep(0.1, 0.95, float(f.k))       # up first, then across
			var to: Vector3 = n + vel * STEP_T * 0.6
			f.p = (f.p0 as Vector3).lerp(to, k); f.p.y = n.y + LIFT * sc * pow(sin(PI * float(f.k)), 0.7)
			f.yaw = lerp_angle(float(f.y0), yaw + clampf(om * STEP_T * 0.6, -0.4, 0.4), k)
			if f.k >= 1.0: f.k = -1.0
			else: up = true
			home = false
			continue
		var off := Vector2(n.x - f.p.x, n.z - f.p.z).length() / (STEP_D * sc) + absf(angle_difference(float(f.yaw), yaw)) / STEP_A
		f.p.y = n.y
		if off > 6.0: f.p = n; f.yaw = yaw; off = 0.0          # moved at a jump
		if off > 0.12: home = false
		if off > wv: wv = off; worst = s
	if new and not up and worst >= 0 and wv > (0.12 if rest else 1.0):
		var f: Dictionary = ft[worst]
		f.k = 0.0; f.p0 = f.p; f.y0 = f.yaw; steps += 1
	if rest and home:
		stop(); return
	var upv := (inv.basis * Vector3.UP).normalized()
	# a leg that is out sideways or behind is too short for a straight-kneed stance: the hips come down a little
	var need := 0.0
	var to: Array = []
	for s in 2:
		to.append(inv * (ft[s].p as Vector3))
		var a := sk.get_bone_global_pose(legs[s][0]).origin
		var kn := sk.get_bone_global_pose(legs[s][1]).origin
		var ln := (a.distance_to(kn) + kn.distance_to((clip[s] as Transform3D).origin)) * 0.992
		var v: Vector3 = to[s] - a
		var h := -v.dot(upv)
		var side := (v + upv * h).length()
		if side < ln: need = maxf(need, h - sqrt(ln * ln - side * side))
	var most := 0.07 * sc / x.basis.get_scale().y
	dip = maxf(minf(need, most), dip * exp(-10.0 * dt))
	if dip > 0.0:
		var hp := sk.get_bone_global_pose(hips); hp.origin -= upv * dip
		var pr := sk.get_bone_parent(hips)
		sk.set_bone_pose_position(hips, (sk.get_bone_global_pose(pr).affine_inverse() * hp).origin if pr >= 0 else hp.origin)
	for s in 2:
		var f: Dictionary = ft[s]
		var g: Transform3D = clip[s]
		var turn := Basis(upv, angle_difference(yaw, float(f.yaw)))
		_reach(sk, legs[s], to[s])
		_set_global(sk, legs[s][2], turn * g.basis.orthonormalized())

func _hands(sk: Skeleton3D) -> void:
	var inv := sk.global_transform.affine_inverse()
	for s in 2:
		var m = marks[s]
		if not is_instance_valid(m) or not m.is_inside_tree(): continue
		var to: Vector3 = inv * (m as Node3D).global_position
		var e := sk.get_bone_global_pose(arms[s][1]).origin
		var sh := sk.get_bone_global_pose(arms[s][0]).origin
		# the elbow hangs down and out
		var w := to - (to - e).normalized() * PALM / maxf(sk.global_basis.get_scale().y, 0.0001)
		_reach(sk, arms[s], w)
		# again with the forearm where it has come to, so the palm meets the tool
		e = sk.get_bone_global_pose(arms[s][1]).origin
		_reach(sk, arms[s], to - (to - e).normalized() * PALM / maxf(sk.global_basis.get_scale().y, 0.0001))

## bends the two-bone limb so that its end is at `to` (skeleton space); the joint between keeps to the side it is on
func _reach(sk: Skeleton3D, b: Array, to: Vector3) -> void:
	var a := sk.get_bone_global_pose(b[0]).origin; var k := sk.get_bone_global_pose(b[1]).origin; var c := sk.get_bone_global_pose(b[2]).origin
	var l1 := a.distance_to(k); var l2 := k.distance_to(c)
	var v := to - a
	var d := clampf(v.length(), absf(l1 - l2) * 1.02, (l1 + l2) * 0.999)
	var dir := v.normalized()
	var old := (c - a).normalized()
	var pole := k - a; pole -= old * pole.dot(old)
	pole = Quaternion(old, dir) * pole
	pole -= dir * pole.dot(dir)
	if pole.length_squared() < 1e-10: return
	pole = pole.normalized()
	var ca := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var kn := a + (dir * ca + pole * sqrt(1.0 - ca * ca)) * l1
	_turn(sk, b[0], Quaternion((k - a).normalized(), (kn - a).normalized()))
	var k2 := sk.get_bone_global_pose(b[1]).origin; var c2 := sk.get_bone_global_pose(b[2]).origin
	_turn(sk, b[1], Quaternion((c2 - k2).normalized(), (a + dir * d - k2).normalized()))

func _turn(sk: Skeleton3D, b: int, q: Quaternion) -> void:
	_set_global(sk, b, Basis(q) * sk.get_bone_global_pose(b).basis.orthonormalized())

func _set_global(sk: Skeleton3D, b: int, g: Basis) -> void:
	var p := sk.get_bone_parent(b)
	var pb := sk.get_bone_global_pose(p).basis.orthonormalized() if p >= 0 else Basis.IDENTITY
	sk.set_bone_pose_rotation(b, (pb.inverse() * g).get_rotation_quaternion())
