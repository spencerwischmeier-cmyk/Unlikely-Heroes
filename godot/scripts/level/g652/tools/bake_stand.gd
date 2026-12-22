extends "res://scripts/level/citlook496/tools/bake_gaits.gd"
## g652: bakes models/citizens/gaits/g652_<species>.res, the clips people stand in, with feet that hold still. Made from the
## clips in gaits/cit_*.res (run bake_gaits.gd first if those change):
##   godot --headless --path . -s res://scripts/level/g652/tools/bake_stand.gd
## In the originals the feet drift 2-15 cm a second over the ground the whole time, stand up to 3 cm higher or lower from one
## clip to the next, and in carry walk on the spot up to 16 cm under the floor. Here each foot is held by its leg (two bones,
## the hips drop a little where a leg would not reach):
##   STAND   idle, look, wave, shout, hop: whenever a foot is down it is in the same place, at the same height and angle, in
##           every clip, so going from one to another moves no foot either
##   carry   the feet stay down through it: people hold it while they stand (walkers with luggage play carrywalk)
##           (the body sank 17 cm through the loop as well and jumped back up at its end: it stays at idle's height)
##   cower   each time a foot comes down it stays where it landed until it lifts, on the floor (after the jump in it both feet
##           used to hang 7 cm above)
## Hands, head and body keep their motion. g652.gd puts these in place of the originals.
const DST := "res://models/citizens/gaits/g652_%s.res"
const STAND := ["idle", "look", "wave", "shout", "hop", "carry"]
const DOWN := 0.03              # m: a toe this close to the clip's lowest is on the ground
const FPS := 30.0
var poles: Array = []

func _go() -> void:
	for sp: String in SPLAY:
		var m: Node3D = load("res://models/citizens/%s.glb" % sp).instantiate(); root.add_child(m)
		sk = m.find_children("*", "Skeleton3D", true, false)[0]
		root_x = m.global_transform.affine_inverse() * sk.global_transform
		var src: AnimationLibrary = load(OUT % sp)
		var pre := ""
		var a0 := src.get_animation("idle"); pre = String(a0.track_get_path(0)).get_slice(":", 0)
		had.clear()
		for c in src.get_animation_list():
			var o := src.get_animation(c)
			for t in o.get_track_count(): if o.track_get_type(t) == Animation.TYPE_ROTATION_3D: had[o.track_get_path(t)] = true
		# where the feet stand: the middle of idle
		var ip := _sample(a0, 60)
		var stance: Array = []
		for s in 2:
			var b := sk.find_bone(["LeftFoot", "RightFoot"][s])
			var g: Array = ip.map(func(p): return _global(p, b))
			var o := Vector3.ZERO
			for x in g: o += (x as Transform3D).origin / g.size()
			stance.append(Transform3D(Basis(_avg(g.map(func(x): return (x as Transform3D).basis.orthonormalized().get_rotation_quaternion()))), o))
		# and which way the knees point in it: one direction per leg, so a leg that is nearly straight never swaps sides
		var knees: Array = []
		for s in 2:
			var k := Vector3.ZERO
			for p in ip:
				var L := _leg(p, s); var d := ((L[2] as Vector3) - (L[0] as Vector3)).normalized()
				var v: Vector3 = (L[1] as Vector3) - (L[0] as Vector3)
				k += v - d * v.dot(d)
			k = (k / ip.size()).normalized()
			knees.append(k)
			print("%s %s knee %s" % [sp, ["left", "right"][s], k.snapped(Vector3.ONE * 0.01)])
		var lib := AnimationLibrary.new()
		for c in STAND + ["cower"]:
			var an := src.get_animation(c)
			var q := _sample(an, maxi(12, int(an.length * FPS)))
			if c == "carry": _level(q, ip)
			if c == "cower": _ground(q, an.length, _low(ip))
			var org: Array = q.map(func(p): return p.duplicate())
			if c in STAND:                       # the legs start from idle's, so the knees never swap sides or twist
				for bn: String in LEGS:
					var b := sk.find_bone(bn); var mq := _mean(ip, b)
					if c != "hop" and c != "shout" or not bn.contains("Toe"):
						for p in q: p[b] = Transform3D(Basis(mq), (p[b] as Transform3D).origin)
			poles = knees if c in STAND else []
			var r := _hold(q, stance if c in STAND else [], c == "carry", org)
			lib.add_animation(c, _anim2(q, an.length, pre))
			print("%s %-6s hips down %.1f cm, still short %.1f cm, swing in %d %%" % [sp, c, r[0] * 100.0, r[1] * 100.0, r[2]])
		lib.set_meta("ankle", [(stance[0] as Transform3D).origin.y, (stance[1] as Transform3D).origin.y])      # g652_mod.gd: how high an ankle is with its foot down
		ResourceSaver.save(lib, DST % sp, ResourceSaver.FLAG_COMPRESS)
		m.free()

## the hips where idle has them, with only the small ups and downs of the clip left
func _level(q: Array, ip: Array) -> void:
	var h := sk.find_bone("Hips"); var n := q.size()
	var o := Vector3.ZERO
	for p in ip: o += (p[h] as Transform3D).origin / ip.size()
	var y: Array = q.map(func(p): return (p[h] as Transform3D).origin)
	for i in n:
		var m := Vector3.ZERO; var w := 0
		for k in range(-20, 21): if i + k >= 0 and i + k < n: m += y[i + k]; w += 1
		var edge := smoothstep(0.0, 1.0, minf(minf(i, n - 1 - i) / 8.0, 1.0))        # the loop's ends meet
		q[i][h] = Transform3D((q[i][h] as Transform3D).basis, o + ((y[i] as Vector3) - m / w) * edge)

## the whole body lowered so that the lower foot stands at height `ref` all through
func _ground(q: Array, length: float, ref: float) -> void:
	var h := sk.find_bone("Hips"); var n := q.size()
	var lo: Array = q.map(func(p): return _low([p]))
	var win := int(0.3 * n / length)
	var fl: Array = []
	for i in n:
		var v := INF
		for k in range(-win, win + 1): v = minf(v, lo[(i + k + n) % n])
		fl.append(v)
	for i in n:
		var v := 0.0
		for k in range(-3, 4): v += fl[(i + k + n) % n] / 7.0
		q[i][h] = Transform3D((q[i][h] as Transform3D).basis, (q[i][h] as Transform3D).origin + root_x.basis.inverse() * Vector3(0, ref - v, 0))

## the poses with their planted feet held; returns [most the hips dropped, most a leg fell short, percent of frames a foot was up]
func _hold(q: Array, stance: Array, down_all: bool, src: Array) -> Array:
	var n := q.size()
	var goal := [[], []]
	var up_n := 0
	for s in 2:
		var side: String = ["Left", "Right"][s]
		var fb := sk.find_bone(side + "Foot"); var tb := sk.find_bone(side + "ToeBase")
		var f: Array = src.map(func(p): var x := _global(p, fb); return Transform3D(x.basis.orthonormalized(), x.origin))
		var ty: Array = src.map(func(p): return _global(p, tb).origin.y)
		var srt := ty.duplicate(); srt.sort()
		var lo: float = srt[int(n * 0.05)]
		var dn: Array = ty.map(func(y): return down_all or y < lo + DOWN)
		# gaps and touches under a tenth of a second are noise
		for want in [false, true]:
			for i in n:
				if dn[i] == want or dn[(i - 1 + n) % n] != want: continue
				var k := 0
				while k < n and dn[(i + k) % n] != want: k += 1
				if k <= 3: for j in k: dn[(i + j) % n] = want
		if not (true in dn): dn.fill(true)
		up_n += dn.count(false)
		# each stretch on the ground: where the foot is held
		var fix: Array = []; fix.resize(n)
		if not (false in dn):
			var h := _spot(f, range(n), stance, s)
			for i in n: fix[i] = h
		else:
			var i0 := 0
			while not (dn[i0] and not dn[(i0 - 1 + n) % n]): i0 += 1
			var i := i0
			while i < i0 + n:
				if not dn[i % n]: i += 1; continue
				var run: Array = []
				while i < i0 + n and dn[i % n]: run.append(i % n); i += 1
				var h := _spot(f, run, stance, s)
				for j in run: fix[j] = h
		for i in n:
			if fix[i] != null: goal[s].append(fix[i]); continue
			# in the air: its own path, bent to start and end where it is held
			var a := i; var b := i; var ka := 0; var kb := 0
			while fix[a] == null: a = (a - 1 + n) % n; ka += 1
			while fix[b] == null: b = (b + 1) % n; kb += 1
			var w := smoothstep(0.0, 1.0, float(ka) / (ka + kb))
			var fa: Transform3D = fix[a]; var ob: Transform3D = f[a]
			var fc: Transform3D = fix[b]; var od: Transform3D = f[b]
			var x: Transform3D = f[i]
			var qa := (fa.basis * ob.basis.inverse()).get_rotation_quaternion(); var qb := (fc.basis * od.basis.inverse()).get_rotation_quaternion()
			var o := x.origin + (fa.origin - ob.origin).lerp(fc.origin - od.origin, w)
			o.y = maxf(o.y, minf(fa.origin.y, fc.origin.y))
			goal[s].append(Transform3D(Basis(qa.slerp(qb, w)) * x.basis, o))
	# the hips come down where a leg is too short, smoothly round the loop
	var hip := sk.find_bone("Hips")
	var need: Array = []; need.resize(n); need.fill(0.0)
	for i in n:
		for s in 2:
			var L := _leg(q[i], s)
			var hp: Vector3 = L[0]; var g: Vector3 = (goal[s][i] as Transform3D).origin
			var reach: float = (L[3] + L[4]) * 0.98
			var flat := Vector2(hp.x - g.x, hp.z - g.z).length()
			var top := g.y + sqrt(maxf(reach * reach - flat * flat, 0.0))
			need[i] = maxf(need[i], hp.y - top)
	var dip: Array = []
	for i in n:
		var v := 0.0
		for k in range(-6, 7): v = maxf(v, float(need[(i + k + n) % n]))
		dip.append(v)
	for pass_ in 3:
		var d2 := dip.duplicate()
		for i in n: d2[i] = (dip[(i - 2 + n) % n] + dip[(i - 1 + n) % n] + dip[i] + dip[(i + 1) % n] + dip[(i + 2) % n]) / 5.0
		dip = d2
	var short := 0.0
	for i in n:
		var h: Transform3D = q[i][hip]
		q[i][hip] = Transform3D(h.basis, h.origin + root_x.basis.inverse() * Vector3(0, -float(dip[i]), 0))
		for s in 2: short = maxf(short, _ik(q[i], s, goal[s][i]))
	return [dip.max(), short, 100 * up_n / (2 * n)]

func _spot(f: Array, run: Array, stance: Array, s: int) -> Transform3D:
	if not stance.is_empty(): return stance[s]
	var o := Vector3.ZERO
	for i in run: o += (f[i] as Transform3D).origin / run.size()
	return Transform3D(Basis(_avg(run.map(func(i): return (f[i] as Transform3D).basis.get_rotation_quaternion()))), o)

## hip, knee, ankle, thigh length, shin length
func _leg(p: Array, s: int) -> Array:
	var side: String = ["Left", "Right"][s]
	var a := _global(p, sk.find_bone(side + "UpLeg")).origin; var b := _global(p, sk.find_bone(side + "Leg")).origin; var c := _global(p, sk.find_bone(side + "Foot")).origin
	return [a, b, c, a.distance_to(b), b.distance_to(c)]

func _ik(p: Array, s: int, g: Transform3D) -> float:
	var side: String = ["Left", "Right"][s]
	var ub := sk.find_bone(side + "UpLeg"); var lb := sk.find_bone(side + "Leg"); var fb := sk.find_bone(side + "Foot")
	var L := _leg(p, s)
	var a: Vector3 = L[0]; var l1: float = L[3]; var l2: float = L[4]
	var to := g.origin - a
	var d := clampf(to.length(), absf(l1 - l2) + 0.001, (l1 + l2) * 0.9995)
	# the knee keeps pointing the way it does
	var dir := to.normalized()
	var pole: Vector3 = poles[s] if not poles.is_empty() else (L[1] as Vector3) - a + Vector3(0, 0, 0.05 * (l1 + l2))
	pole -= dir * pole.dot(dir)
	pole = pole.normalized()
	var ca := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var knee := a + dir * l1 * ca + pole * l1 * sqrt(1.0 - ca * ca)
	_turn(p, ub, Basis(Quaternion(((L[1] as Vector3) - a).normalized(), (knee - a).normalized())))
	var c2 := _global(p, fb).origin; var k2 := _global(p, lb).origin
	_turn(p, lb, Basis(Quaternion((c2 - k2).normalized(), (a + dir * d - k2).normalized())))
	var fx := _global(p, fb)
	_turn(p, fb, g.basis * fx.basis.orthonormalized().inverse())
	return maxf(to.length() - d, 0.0)

## as _anim, but keyed so that a held foot stays within a millimetre or two (Animation.optimize left single wrong frames)
func _anim2(poses: Array, length: float, pre: String) -> Animation:
	var an := Animation.new(); an.length = length; an.loop_mode = Animation.LOOP_LINEAR
	var n := poses.size()
	for b in sk.get_bone_count():
		var np := NodePath("%s:%s" % [pre, sk.get_bone_name(b)])
		if sk.get_bone_name(b) == "Hips":
			var o: Array = poses.map(func(p): return (p[b] as Transform3D).origin)
			var t := an.add_track(Animation.TYPE_POSITION_3D); an.track_set_path(t, np)
			var mm := 0.0002 / root_x.basis.x.length()
			for i in _keys(n, func(i, j, k): return (o[i] as Vector3).lerp(o[j], float(k - i) / (j - i)).distance_to(o[k]) < mm): an.position_track_insert_key(t, length * i / n, o[i])
		if had.has(np):
			var q: Array = poses.map(func(p): return (p[b] as Transform3D).basis.get_rotation_quaternion().normalized())
			var tol := 0.0007 if sk.get_bone_name(b) in LEGS or sk.get_bone_name(b) == "Hips" else 0.005
			var t := an.add_track(Animation.TYPE_ROTATION_3D); an.track_set_path(t, np)
			for i in _keys(n, func(i, j, k): return (q[i] as Quaternion).slerp(q[j], float(k - i) / (j - i)).angle_to(q[k]) < tol): an.rotation_track_insert_key(t, length * i / n, q[i])
	return an

## which of n frames need a key: from each one, the furthest whose straight line passes near enough to all between
func _keys(n: int, near: Callable) -> Array:
	var out: Array = [0]; var i := 0
	while i < n - 1:
		var j := i + 1
		while j + 1 < n and j - i < 24:
			var ok := true
			for k in range(i + 1, j + 1): if not near.call(i, j + 1, k): ok = false; break
			if not ok: break
			j += 1
		out.append(j); i = j
	return out
