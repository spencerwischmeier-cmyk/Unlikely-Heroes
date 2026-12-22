extends SceneTree
## citlook496: bakes models/citizens/gaits/<species>.res from the clips the citizens already have (cit_*.glb): every clip,
## and for the walking ones a version per way of walking (run@0..run@3, and @k for children). citlook496.gd hands each
## person a library with the plain names, so nothing that plays a clip has to know.
##   godot --headless --path . -s res://scripts/level/citlook496/tools/bake_gaits.gd
## For run, run2 and sneak:
##   GAIT    the swing of legs and arms is made bigger or smaller round its own middle, with a little lean or waddle (GAITS)
##   PLANT   the clip is re-timed so the planted foot moves back at one steady speed (in the original it speeds up and
##           slows down through a step, so no single playback speed could hold it still on the ground)
## carry has almost no steps (people with luggage glided along), so carrywalk is made: the legs of run2 under
## carry's upper body.
## sneak keeps its own legs in every gait (scaled, its feet no longer meet the ground cleanly).
## SPLAY: degrees each upper arm is turned outward so hands stay out of coats and aprons (left, right), the smallest that
## gets a hand under 2 % inside the body on average (found by trying 0-40 degrees on every clip, capped at 20).
## The library carries metas: stride (clip -> m/s at speed 1) and offset (clip -> metres to lift the model).
const OUT := "res://models/citizens/gaits/%s.res"
const KID := preload("res://scripts/level/citlook496/citlook496.gd").KID
const WALKS := ["run", "run2", "sneak"]
const KIDS := ["cit_mole", "cit_frog"]    # the kinds life43 has children of
const KID_GAIT := {legs = 1.05, arms = 1.25, lean = 0.0, sway = 3.0}
const N := 32
const GAITS := [
	{legs = 1.0, arms = 1.0, lean = 0.0, sway = 0.0},     # as made
	{legs = 0.88, arms = 1.15, lean = 5.0, sway = 0.0, out = 8},    # brisk: short quick steps, leaning in
	{legs = 0.96, arms = 0.65, lean = -4.0, sway = 5.0},  # heavy: upright, quiet arms, rocks side to side
	{legs = 1.07, arms = 0.9, lean = 1.0, sway = 2.0},    # striding: longer steps
]
const SPLAY := {
	"cit_bird": {hop = [0, 5], idle = [0, 5], look = [20, 5], run = [0, 5], run2 = [0, 5], shout = [15, 15]},
	"cit_frog": {hop = [5, 0], wave = [5, 0]},
	"cit_goat": {hop = [0, 5], look = [20, 0], run = [10, 0], run2 = [5, 5], shout = [5, 10], wave = [5, 0]},
	"cit_mole": {cower = [5, 0], hop = [15, 10], idle = [0, 10], look = [20, 10], run = [24, 20], run2 = [8, 10], shout = [15, 15], wave = [15, 0]},
}
const LEGS := ["LeftUpLeg", "LeftLeg", "LeftFoot", "LeftToeBase", "RightUpLeg", "RightLeg", "RightFoot", "RightToeBase"]
const ARMS := ["LeftArm", "LeftForeArm", "RightArm", "RightForeArm"]
const CARRY_BODY := ["Spine01", "Spine", "neck", "Head", "LeftShoulder", "LeftArm", "LeftForeArm", "LeftHand", "RightShoulder", "RightArm", "RightForeArm", "RightHand"]
var ran := false
var had := {}                  # paths of the bones the original clips turn
var sk: Skeleton3D
var root_x: Transform3D        # skeleton space -> the model's meters

func _process(_d: float) -> bool:
	if not ran: ran = true; _go(); quit()
	return false

func _go() -> void:
	DirAccess.make_dir_recursive_absolute("res://models/citizens/gaits")
	for sp: String in SPLAY:
		var m: Node3D = load("res://models/m54/%s.glb" % sp).instantiate(); root.add_child(m)
		sk = m.find_children("*", "Skeleton3D", true, false)[0]
		root_x = m.global_transform.affine_inverse() * sk.global_transform
		var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
		var pre := ""
		had.clear()
		for c in ap.get_animation_list():
			var o := ap.get_animation(c)
			for t in o.get_track_count():
				if o.track_get_type(t) == Animation.TYPE_ROTATION_3D: had[o.track_get_path(t)] = true
		var a0 := ap.get_animation("run2")
		for t in a0.get_track_count(): pre = String(a0.track_get_path(t)).get_slice(":", 0); break
		var idle_low := _low(_sample(ap.get_animation("idle"), 48))
		var lib := AnimationLibrary.new()
		var stride := {}; var offset := {}
		for c in ap.get_animation_list():
			var an := ap.get_animation(c)
			var len := an.length
			var walk: bool = c in WALKS
			var poses := _sample(an, N if walk else maxi(24, int(len * 30.0)))
			_splay(poses, SPLAY[sp].get(c, [0, 0]))
			if c == "carry": offset[c] = idle_low - _low(poses)
			if not walk: lib.add_animation(c, _anim(poses, _even(poses.size(), len), len, pre))
			for g in GAITS.size() + (1 if sp in KIDS else 0):
				var kid := g == GAITS.size()
				if not walk and not kid: continue
				var q: Array = poses.map(func(x): return x.duplicate())
				if walk: _gait(q, KID_GAIT if kid else _way(sp, g), c != "sneak")
				_store(lib, stride, offset, c, g, q, len, walk, kid, idle_low, pre, sp)
		# carrywalk: the hips and legs of run2 under carry's upper body, which stays facing the way it does in carry
		var run2 := ap.get_animation("run2")
		var cp := _sample(ap.get_animation("carry"), 48)
		var sp0 := sk.find_bone("Spine02")
		var up := Basis(_avg(cp.map(func(x): return _global(x, sp0).basis.orthonormalized().get_rotation_quaternion())))
		var hold := {}
		for g in GAITS.size() + (1 if sp in KIDS else 0):
			var kid := g == GAITS.size()
			var way: Dictionary = KID_GAIT if kid else _way(sp, g)
			var q := _sample(run2, N)
			_gait(q, way.merged({arms = 1.0, lean = 0.0, sway = 0.0, out = 0}, true), true)
			for bn in CARRY_BODY:
				var i := sk.find_bone(bn); var r := _mean(cp, i)
				for x in q: x[i] = Transform3D(Basis(r), (x[i] as Transform3D).origin)
			var tilt := Basis(Vector3.RIGHT, deg_to_rad(float(way.lean) * 0.6))
			for x in q:
				var pb := _global(x, sk.get_bone_parent(sp0)).basis.orthonormalized()
				x[sp0] = Transform3D(pb.inverse() * tilt * up, (x[sp0] as Transform3D).origin)
			_store(lib, stride, offset, "carrywalk", g, q, run2.length, true, kid, idle_low, pre, sp)
			# where the hands are, for the bag: middle and how far apart
			var mid := Vector3.ZERO; var gap := 0.0
			for x in q:
				var l := _global(x, sk.find_bone("LeftHand")).origin; var r := _global(x, sk.find_bone("RightHand")).origin
				mid += (l + r) * 0.5 / q.size(); gap += absf(l.x - r.x) / q.size()
			hold["%d" % g] = [mid + Vector3(0, offset.get("carrywalk@%d" % g, 0.0), 0), gap]
			print("%s carrywalk@%d hands at %s, %.2f apart" % [sp, g, hold["%d" % g][0], gap])
		lib.set_meta("hold", hold)
		lib.set_meta("stride", stride); lib.set_meta("offset", offset)
		ResourceSaver.save(lib, OUT % sp, ResourceSaver.FLAG_COMPRESS)
		m.free()

## the mole's legs are so short that a brisk step any shorter turns into a blur at a run
func _way(sp: String, g: int) -> Dictionary:
	if sp == "cit_mole" and g == 1: return {legs = 0.96, arms = 1.15, lean = 6.0, sway = 0.0, out = 8}
	return GAITS[g]

func _store(lib: AnimationLibrary, stride: Dictionary, offset: Dictionary, c: String, g: int, q: Array, len: float, walk: bool, kid: bool, idle_low: float, pre: String, sp: String) -> void:
	var key := "%s@%s" % [c, "k" if kid else str(g)]
	if kid: _child(q)
	if not walk:
		lib.add_animation(key, _anim(q, _even(q.size(), len), len, pre)); return
	var r := _plant(q, len)
	lib.add_animation(key, _anim(q, r.times, r.length, pre))
	stride[key] = r.stride; offset[key] = 0.0 if kid else idle_low - _low(q)
	print("%s %-11s stride %.2f slip before %4.1f%% after %4.1f%%  offset %.3f" % [sp, key, r.stride, r.slip0, r.slip1, offset[key]])

## a child: the runtime sets KID as bone scales once; here the hips come down so the shorter legs still reach the ground
func _child(q: Array) -> void:
	var before := _low(q)
	for p in q:
		for bn: String in KID:
			var b := sk.find_bone(bn); var l: Transform3D = p[b]
			p[b] = Transform3D(l.basis.orthonormalized().scaled_local(Vector3.ONE * float(KID[bn])), l.origin)
	var d := root_x.basis.inverse() * Vector3(0, before - _low(q), 0)
	var h := sk.find_bone("Hips")
	for p in q: p[h] = Transform3D((p[h] as Transform3D).basis, (p[h] as Transform3D).origin + d)

func _even(n: int, length: float) -> Array:
	var t: Array = []
	for i in n: t.append(length * i / n)
	return t

## n poses round the loop: Array of [bone] -> local Transform3D
func _sample(an: Animation, n: int) -> Array:
	var rot := {}; var pos := {}
	for t in an.get_track_count():
		var b := sk.find_bone(String(an.track_get_path(t)).get_slice(":", 1))
		if b < 0: continue
		if an.track_get_type(t) == Animation.TYPE_ROTATION_3D: rot[b] = t
		elif an.track_get_type(t) == Animation.TYPE_POSITION_3D and b == sk.find_bone("Hips"): pos[b] = t
	var out: Array = []
	for i in n:
		var tm := an.length * i / n
		var p: Array = []
		for b in sk.get_bone_count():
			var r := sk.get_bone_rest(b)
			var q: Quaternion = an.rotation_track_interpolate(rot[b], tm) if rot.has(b) else r.basis.get_rotation_quaternion()
			var o: Vector3 = an.position_track_interpolate(pos[b], tm) if pos.has(b) else r.origin
			p.append(Transform3D(Basis(q), o))
		out.append(p)
	return out

func _mean(poses: Array, b: int) -> Quaternion:
	return _avg(poses.map(func(p): return (p[b] as Transform3D).basis.get_rotation_quaternion()))

func _avg(qs: Array) -> Quaternion:
	var s := Vector4.ZERO
	for q: Quaternion in qs:
		var k := -1.0 if q.dot(qs[0]) < 0.0 else 1.0
		s += Vector4(q.x, q.y, q.z, q.w) * k
	s = s.normalized()
	return Quaternion(s.x, s.y, s.z, s.w)

func _global(p: Array, b: int) -> Transform3D:
	var x: Transform3D = p[b]
	var k := sk.get_bone_parent(b)
	while k >= 0: x = (p[k] as Transform3D) * x; k = sk.get_bone_parent(k)
	return root_x * x

## turn a bone by r given in the model's own axes, about its joint
func _turn(p: Array, b: int, r: Basis) -> void:
	var k := sk.get_bone_parent(b)
	var pb := (_global(p, k) if k >= 0 else root_x).basis.orthonormalized()
	var l: Transform3D = p[b]
	p[b] = Transform3D((pb.inverse() * r * pb * l.basis).orthonormalized(), l.origin)

func _splay(poses: Array, deg: Array) -> void:
	for s in 2:
		var th := deg_to_rad(float(deg[s])) * (1.0 if s == 0 else -1.0)
		if th == 0.0: continue
		var b := sk.find_bone(["LeftArm", "RightArm"][s])
		for p in poses: _turn(p, b, Basis(Vector3.BACK, th) * Basis(Vector3.UP, th * 0.6))

func _gait(poses: Array, g: Dictionary, legs_too: bool) -> void:
	_splay(poses, [g.get("out", 0), g.get("out", 0)])       # wide swings need a bit more room at the sides
	for set_ in [[LEGS, g.legs if legs_too else 1.0], [ARMS, g.arms]]:
		if is_equal_approx(set_[1], 1.0): continue
		for bn in set_[0]:
			var b := sk.find_bone(bn); var m := _mean(poses, b)
			for p in poses:
				var l: Transform3D = p[b]; var q := l.basis.get_rotation_quaternion()
				if q.dot(m) < 0.0: q = -q
				var d := (m.inverse() * q).normalized()
				p[b] = Transform3D(Basis(m * Quaternion(d.get_axis().normalized(), d.get_angle() * float(set_[1]))) if d.get_angle() > 0.002 else l.basis, l.origin)
	var sp := sk.find_bone("Spine02"); var hd := sk.find_bone("Head")
	var lf := sk.find_bone("LeftFoot"); var rf := sk.find_bone("RightFoot")
	for p in poses:
		# rock toward the foot that is down
		var w := clampf((_global(p, rf).origin.y - _global(p, lf).origin.y) / 0.12, -1.0, 1.0)
		var r := Basis(Vector3.RIGHT, deg_to_rad(float(g.lean))) * Basis(Vector3.BACK, -deg_to_rad(float(g.sway)) * w)
		_turn(p, sp, r)
		_turn(p, hd, Basis(Vector3.RIGHT, -deg_to_rad(float(g.lean)) * 0.7) * Basis(Vector3.BACK, deg_to_rad(float(g.sway)) * w * 0.6))

func _feet(p: Array) -> Array:
	var out: Array = []
	for s in ["Left", "Right"]:
		var a := _global(p, sk.find_bone(s + "Foot")).origin; var b := _global(p, sk.find_bone(s + "ToeBase")).origin
		out.append([a, b])
	return out

func _low(poses: Array) -> float:
	var lo := INF
	for p in poses:
		for f in _feet(p): lo = minf(lo, minf(f[0].y, f[1].y))
	return lo

## per step between poses: how far (m) the planted foot goes back, NAN while no foot is down
func _back(poses: Array) -> Array:
	var ft := poses.map(func(p): return _feet(p))
	var lo := INF; var hi := -INF
	for f in ft:
		for s in 2: var y := minf(f[s][0].y, f[s][1].y); lo = minf(lo, y); hi = maxf(hi, y)
	var band := lo + 0.15 * (hi - lo)
	var out: Array = []
	for i in poses.size():
		var j := (i + 1) % poses.size()
		var best := NAN; var by := INF
		for s in 2:
			var k := 0 if ft[i][s][0].y < ft[i][s][1].y else 1
			var y: float = maxf(ft[i][s][k].y, ft[j][s][k].y)
			if y < band and y < by: by = y; best = ft[i][s][k].z - ft[j][s][k].z
		out.append(best)
	return out

func _slip(back: Array, dt: Array, v: float) -> float:
	var s := 0.0; var g := 0.0
	for i in back.size():
		if is_nan(back[i]): continue
		s += absf(back[i] - v * dt[i]); g += v * dt[i]
	return 100.0 * s / maxf(g, 0.001)

func _plant(poses: Array, length: float) -> Dictionary:
	var n := poses.size(); var back := _back(poses)
	var d0 := length / n
	var tot := 0.0; var c := 0
	for b in back: if not is_nan(b): tot += b; c += 1
	var v := tot / (c * d0)
	var w: Array = []
	for b in back: w.append(1.0 if is_nan(b) else clampf(b / d0 / v, 0.45, 1.9))
	# a little smoothing, so the body doesn't lurch
	var w2: Array = []
	for i in n: w2.append(0.2 * w[(i - 1 + n) % n] + 0.6 * w[i] + 0.2 * w[(i + 1) % n])
	var times: Array = []; var dts: Array = []; var t := 0.0
	for x in w2: times.append(t); dts.append(d0 * x); t += d0 * x
	var ds := 0.0; var ts := 0.0
	for i in n: if not is_nan(back[i]): ds += back[i]; ts += dts[i]
	var d0s: Array = []; d0s.resize(n); d0s.fill(d0)
	return {times = times, length = t, stride = ds / ts, slip0 = _slip(back, d0s, v), slip1 = _slip(back, dts, ds / ts)}

func _anim(poses: Array, times: Array, length: float, pre: String) -> Animation:
	var an := Animation.new(); an.length = length; an.loop_mode = Animation.LOOP_LINEAR
	for b in sk.get_bone_count():
		var np := NodePath("%s:%s" % [pre, sk.get_bone_name(b)])
		var still := true; var pstill := true
		var p0: Transform3D = poses[0][b]
		for p in poses:
			if not (p[b] as Transform3D).basis.is_equal_approx(p0.basis): still = false
			if (p[b] as Transform3D).origin.distance_to(p0.origin) * root_x.basis.x.length() > 0.0004: pstill = false     # 0.4 mm
		# only what the original clips move, and of the positions only the hips: the others never change and are the skeleton's
		# own (to under 1 cm). It halves the tracks, which pays for four gaits of data where there was one clip
		if sk.get_bone_name(b) == "Hips":
			var t := an.add_track(Animation.TYPE_POSITION_3D); an.track_set_path(t, np)
			for i in (1 if pstill else poses.size()): an.position_track_insert_key(t, times[i], (poses[i][b] as Transform3D).origin)
		if had.has(np):
			var t := an.add_track(Animation.TYPE_ROTATION_3D); an.track_set_path(t, np)
			for i in (1 if still else poses.size()): an.rotation_track_insert_key(t, times[i], (poses[i][b] as Transform3D).basis.get_rotation_quaternion())
	an.optimize(0.004, 0.01, 4)
	return an
