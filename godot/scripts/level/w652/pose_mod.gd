extends SkeletonModifier3D
## w652 / w653: a hand put somewhere, a head turned to something, a lean, on top of a citizen's clip (and life107's layer).
## One per person, made the first time they do a habit and switched off (`active`) between habits. The citizens share one
## bone layout and face +Z at rest with their left at +X, so one script suits all four.
## The director writes `arms`, `look`, `lean`, `dip` and the weight `w` (0..1, already eased).
##   arms[i] (0 right, 1 left): {} = leave it to the clip, or { ref, v, pole }: the hand goes to `v` from `ref`:
##     "sh" the shoulder, "head" the head, "chest" the upper spine, all in arm lengths along the body's own axes (x to
##     that arm's side, y up, z ahead); "world" a world point; "aim" straight out toward a world point
##   look: a world point the face turns to (LOOK_MAX at most), or INF

const LOOK_MAX := 1.05
var w := 0.0
var arms: Array = [{}, {}]
var look := Vector3.INF
var look_w := 1.0
var lean := 0.0                 # rad, + forward
var dip := 0.0                  # rad, the head, + down
var ok := false
var fat := 0.0                  # arm lengths the hands are kept further out in front (round bellies)
var arm_len := 1.0              # skeleton units
var us := 0
var b := {}
const BONES := ["Spine02", "Spine", "neck", "Head", "headfront", "RightArm", "RightForeArm", "RightHand", "LeftArm", "LeftForeArm", "LeftHand"]

func setup() -> bool:
	var sk := get_skeleton()
	if sk == null: return false
	for n in BONES:
		b[n] = sk.find_bone(n)
		if b[n] < 0: return false
	var r := func(n: String) -> Vector3: return sk.get_bone_global_rest(b[n]).origin
	arm_len = r.call("RightArm").distance_to(r.call("RightForeArm")) + r.call("RightForeArm").distance_to(r.call("RightHand"))
	ok = arm_len > 0.0
	return ok

func _o(sk: Skeleton3D, n: String) -> Vector3: return sk.get_bone_global_pose(b[n]).origin

## turn bone `n` by the skeleton-space rotation q, at weight k
func _turn(sk: Skeleton3D, n: String, q: Quaternion, k: float) -> void:
	var i: int = b[n]
	var par := sk.get_bone_parent(i)
	var g := sk.get_bone_global_pose(par).basis.get_rotation_quaternion() if par >= 0 else Quaternion.IDENTITY
	sk.set_bone_pose_rotation(i, (g.inverse() * Quaternion.IDENTITY.slerp(q, k) * g * sk.get_bone_pose_rotation(i)).normalized())

func _process_modification() -> void:
	if not ok or w <= 0.001: return
	var sk := get_skeleton()
	if sk == null: return
	if lean != 0.0:
		_turn(sk, "Spine02", Quaternion(Vector3.RIGHT, lean * 0.6), w)
		_turn(sk, "Spine", Quaternion(Vector3.RIGHT, lean * 0.4), w)
	var inv := sk.global_transform.affine_inverse()
	if look != Vector3.INF or dip != 0.0:
		var hd := _o(sk, "Head")
		var f := (_o(sk, "headfront") - hd).normalized()
		var q := Quaternion.IDENTITY
		if look != Vector3.INF:
			var to := (inv * look - hd).normalized()
			# no owl turns: what is asked for is brought within reach of straight ahead first
			var yaw := clampf(atan2(to.x, to.z), -LOOK_MAX, LOOK_MAX)
			var pit := clampf(asin(clampf(to.y, -1.0, 1.0)), -0.75, 0.7)
			to = Vector3(sin(yaw) * cos(pit), sin(pit), cos(yaw) * cos(pit))
			var y0 := atan2(f.x, f.z); var p0 := asin(clampf(f.y, -1.0, 1.0))
			# yaw and pitch apart, so the head doesn't roll
			q = Quaternion(Vector3.UP, clampf(angle_difference(y0, yaw), -1.4, 1.4)) * Quaternion(Vector3.UP, y0) * Quaternion(Vector3.RIGHT, p0 - pit) * Quaternion(Vector3.UP, -y0)
		if dip != 0.0: q = q * Quaternion(Vector3.RIGHT, dip)
		_turn(sk, "neck", q, w * look_w * 0.4)
		_turn(sk, "Head", q, w * look_w * 0.6)
	for i in 2:
		var a: Dictionary = arms[i]
		if not a.is_empty(): _arm(sk, inv, i, a)

func _arm(sk: Skeleton3D, inv: Transform3D, side: int, a: Dictionary) -> void:
	var s := "Left" if side == 1 else "Right"
	var sx := 1.0 if side == 1 else -1.0
	var ps := _o(sk, s + "Arm"); var pe := _o(sk, s + "ForeArm"); var ph := _o(sk, s + "Hand")
	var l1 := ps.distance_to(pe); var l2 := pe.distance_to(ph)
	var v: Vector3 = a.v
	var t := Vector3.ZERO
	match String(a.ref):
		"world": t = inv * v
		"aim": t = ps + (inv * v - ps).normalized() * (l1 + l2) * 0.985
		_:
			var o := ps
			if a.ref == "head": o = _o(sk, "Head")
			elif a.ref == "chest": o = _o(sk, "Spine")
			t = o + Vector3(v.x * sx, v.y, v.z + fat) * arm_len
	var d := t - ps
	var dl := clampf(d.length(), absf(l1 - l2) + 0.02 * (l1 + l2), (l1 + l2) * 0.99)
	d = d.normalized()
	var pole: Vector3 = a.get("pole", Vector3(0.5, -1.0, -0.2))
	pole.x *= sx
	pole = (pole - d * pole.dot(d))
	pole = pole.normalized() if pole.length() > 0.01 else Vector3(sx, 0, 0)
	var ca := clampf((l1 * l1 + dl * dl - l2 * l2) / (2.0 * l1 * dl), -1.0, 1.0)
	var e := ps + (d * ca + pole * sqrt(1.0 - ca * ca)) * l1
	var k: float = w * float(a.get("w", 1.0))
	_turn(sk, s + "Arm", Quaternion((pe - ps).normalized(), (e - ps).normalized()), k)
	# the forearm from where the upper arm really ended up (part-way in, it is still on its way too)
	var pe2 := _o(sk, s + "ForeArm"); var ph2 := _o(sk, s + "Hand")
	_turn(sk, s + "ForeArm", Quaternion((ph2 - pe2).normalized(), (ps + d * dl - pe2).normalized()), k)
	if a.has("hand"):                 # the way the fingers go (body axes); without it they carry on along the forearm
		var f := (_o(sk, s + "Hand") - pe2).normalized()
		var h: Vector3 = a.hand
		_turn(sk, s + "Hand", Quaternion(f, Vector3(h.x * sx, h.y, h.z).normalized()), k)
