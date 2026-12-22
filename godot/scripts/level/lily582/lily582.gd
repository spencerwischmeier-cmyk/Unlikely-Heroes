extends RefCounted
## lily582 (PC only, `--no-lily582` leaves it out): the Roof Gardens' water pieces up close (areas/gardens.gd,
## gardens/garden_kit.gd channel()). The big lily pad on the hop to the Hive Grove and the small ones in the koi pond were
## plain discs, the stream's edges one long block, the gull's stump a smooth drum, and the pond's rim a solid drum whose lid
## lay above the water and hid the koi. Now: notched pads with veins and a turned-up edge, coping stones round an open
## pond, a turned fountain bowl that holds water, a stump with bark, roots and rings. Same places, sizes, colours, colliders.

static var ON: bool = not OS.get_cmdline_user_args().has("--no-lily582") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const K511 := preload("res://scripts/level/kit511/kit511.gd")

static var _small: Mesh
static var _curb: Mesh

## The pad Vesk hops on: 1.55 across the middle, its top level with the collider's.
static func pad(mi: MeshInstance3D) -> void:
	if not ON: return
	mi.mesh = _pad(1.55, 0.4, 0.05); mi.material_override = _tinted(mi.material_override); mi.rotation.y = 0.9

## The stalk under it: tapered and bent, trailing a few roots.
static func stalk(mi: MeshInstance3D) -> void:
	if not ON: return
	var st := J535._tool()
	_tube(st, [Vector3(0, 1.2, 0), Vector3(0.05, 0.7, 0.03), Vector3(0.12, 0.1, 0.02), Vector3(0.08, -0.5, -0.05), Vector3(-0.02, -0.95, -0.03)], [0.13, 0.085, 0.075, 0.07, 0.085])
	for i in 7:
		var a := TAU * i / 7.0; var o := Vector3(cos(a), 0, sin(a)); var l := 0.34 + 0.1 * (i % 3)
		_tube(st, [Vector3(-0.02, -0.9, -0.03), Vector3(-0.02, -1.0, -0.03) + o * 0.1, Vector3(-0.02, -1.0 - l * 0.55, -0.03) + o * 0.15, Vector3(-0.02, -1.0 - l, -0.03) + o * 0.1], [0.035, 0.024, 0.014, 0.004])
	mi.mesh = st.commit()

static func small_pad(mi: MeshInstance3D, i: int) -> void:
	if not ON: return
	if _small == null: _small = _pad(0.28, 0.02, 0.012)
	mi.mesh = _small; mi.material_override = _tinted(mi.material_override); mi.rotation.y = i * 2.1

## The pond's drum becomes a ring of coping stones on a low wall, open in the middle, with a dark bed under the water.
static func pond(rim: MeshInstance3D) -> void:
	if not ON: return
	var st := J535._tool(); const N := 20
	for i in N:
		var a := TAU * i / N; var w := TAU / N
		_arc(st, [Vector2(1.74, 0.09), Vector2(1.72, 0.12), Vector2(1.73, 0.155), Vector2(1.76, 0.17), Vector2(2.03, 0.17), Vector2(2.065, 0.155), Vector2(2.075, 0.12), Vector2(2.055, 0.09)], a, a + w, 3)
		_arc(st, [Vector2(1.77, -0.17), Vector2(1.77, 0.085), Vector2(2.02, 0.085), Vector2(2.04, 0.06), Vector2(2.045, -0.17)], a + w * 0.5, a + w * 1.5, 3)
	rim.mesh = st.commit()
	var bed := MeshInstance3D.new(); bed.mesh = K511._lathe([Vector2(0, -0.1), Vector2(1.6, -0.1), Vector2(1.79, 0.08)] as Array[Vector2])
	var m: StandardMaterial3D = rim.material_override.duplicate(); m.albedo_color = m.albedo_color.darkened(0.55); bed.material_override = m
	bed.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; rim.add_child(bed)

static func fountain(K, foot: MeshInstance3D, bowl: MeshInstance3D, spout: MeshInstance3D) -> void:
	if not ON: return
	foot.mesh = K511._lathe([Vector2(0, 0.36), Vector2(0.13, 0.36), Vector2(0.12, 0.26), Vector2(0.17, 0.22), Vector2(0.17, 0.17), Vector2(0.13, 0.13), Vector2(0.15, 0.0),
		Vector2(0.22, -0.1), Vector2(0.24, -0.16), Vector2(0.37, -0.18), Vector2(0.4, -0.21), Vector2(0.4, -0.3), Vector2(0, -0.3)] as Array[Vector2])
	bowl.mesh = K511._lathe([Vector2(0, -0.03), Vector2(0.3, -0.01), Vector2(0.5, 0.05), Vector2(0.55, 0.085), Vector2(0.58, 0.095), Vector2(0.605, 0.085), Vector2(0.61, 0.06),
		Vector2(0.59, 0.03), Vector2(0.52, -0.01), Vector2(0.36, -0.065), Vector2(0.16, -0.09), Vector2(0, -0.09)] as Array[Vector2])
	var pool := MeshInstance3D.new(); pool.mesh = _disc(0.54); pool.material_override = K.water_mat; pool.position.y = 0.068
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; bowl.add_child(pool)
	# the water: up the middle, over, and back down into the bowl
	var line: Array[Vector2] = [Vector2(0.035, -0.18), Vector2(0.03, 0.1), Vector2(0.045, 0.18), Vector2(0.1, 0.2), Vector2(0.18, 0.16), Vector2(0.25, 0.06), Vector2(0.3, -0.07), Vector2(0.33, -0.18)]
	var st := J535._tool()
	for i in line.size() - 1:
		for s in 20:
			for c in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var p := line[i + c[0]]; var a: float = TAU * (s + c[1]) / 20.0
				st.set_normal(Vector3(cos(a), 0.4, sin(a)).normalized()); st.set_uv(Vector2(0.5 + 0.3 * cos(a), 0.62 * (i + c[0]) / (line.size() - 1.0)))
				st.add_vertex(Vector3(cos(a) * p.x, p.y, sin(a) * p.x))
	st.index(); spout.mesh = st.commit()

## One side of a stream: coping stones in a row where one long block lay.
static func curb(K, along_x: bool, len: float, h: float, at: Vector3) -> bool:
	if not ON: return false
	if _curb == null:
		var st := J535._tool(); J535._box(st, Vector3(0.55, 0.3, 0.22), Vector3.ZERO, 0.035)
		var out := J535._tool(); out.append_from(st.commit(), 0, Transform3D(Basis.from_scale(Vector3(1 / 0.55, 1 / 0.3, 1 / 0.2)), Vector3.ZERO)); out.index(); _curb = out.commit()
	var n := maxi(1, roundi(len / 0.55)); var l := len / n
	for i in n:
		var low := 0.012 * ((i * 7) % 3); var o := (i + 0.5) * l - len * 0.5
		var turn := Basis(Vector3.UP, (0.0 if along_x else PI / 2) + 0.012 * ((i * 5) % 3 - 1))
		K.add_inst("curb582", _curb, K.stone_mat, Transform3D(turn.scaled_local(Vector3(l - 0.012, h - low, 0.2)), at + (Vector3(o, -low * 0.5, 0) if along_x else Vector3(0, -low * 0.5, o))))
	return true

## The gull's stump, 1.2 high: ridged bark, roots that run out over the lawn, a sawn top with rings.
static func stump(mi: MeshInstance3D) -> void:
	if not ON: return
	const S := 72; var ys := [-0.62, -0.5, -0.36, -0.15, 0.1, 0.35, 0.52, 0.585]
	var at := func(i: int, s: int) -> Vector3:
		var a := TAU * (s % S) / S; var y: float = ys[i]; var t := (y + 0.6) / 1.2
		var r := lerpf(0.66, 0.55, clampf(t, 0, 1)); var foot := pow(clampf(1.0 - t * 2.4, 0.0, 1.0), 2.0)
		r += foot * (0.1 + 0.26 * pow(maxf(0.0, cos(a * 3.0 + 0.6 * sin(a))), 2.0))
		r += (absf(sin(a * 13.0 + sin(y * 3.0 + a * 2.0))) - 0.6) * 0.05 * (1.0 - 0.4 * float(i == 7))
		return Vector3(cos(a) * r, y, sin(a) * r)
	var st := J535._tool(); st.set_smooth_group(0)
	for i in ys.size() - 1:
		for s in S:
			for c in [[0, 0], [1, 1], [1, 0], [0, 0], [0, 1], [1, 1]]:
				var u: float = float(s + c[1]) / S; st.set_uv(Vector2(u * 4.0, ys[i + c[0]])); st.add_vertex(at.call(i + c[0], s + c[1]))
	st.generate_normals(); st.index(); mi.mesh = st.commit()
	var top := J535._tool(); top.set_smooth_group(-1)
	var rings := [0.0, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.88, 0.94, 1.0]
	for i in rings.size() - 1:
		var c0 := 1.0 if i % 2 == 0 else 0.82
		if i >= rings.size() - 2: c0 = 0.4
		for s in S:
			for c in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var e: Vector3 = at.call(7, s + c[1]); var k: float = rings[i + c[0]]
				top.set_color(Color(c0, c0, c0)); top.set_normal(Vector3.UP); top.set_uv(Vector2(e.x, e.z) * k); top.add_vertex(Vector3(e.x * k, 0.585 + 0.015 * (1.0 - k * k), e.z * k))
	top.index()
	var cap := MeshInstance3D.new(); cap.mesh = top.commit()
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.72, 0.55, 0.36); m.roughness = 0.9; m.vertex_color_use_as_albedo = true
	cap.material_override = m; mi.add_child(cap)

## The same material, shaded by the mesh's corner colours.
static func _tinted(m: Material) -> Material:
	var s: StandardMaterial3D = m.duplicate(); s.vertex_color_use_as_albedo = true; return s

## A lily pad `r` wide inside a box `h` high: a notch, veins from the middle, an edge that turns up by `lip`, ribs below.
static func _pad(r: float, h: float, lip: float) -> Mesh:
	var S := 66 if r > 1.0 else 44; const V := 11.0; var rows := [0.0, 0.14, 0.3, 0.5, 0.7, 0.86, 0.95, 1.0]
	var st := J535._tool(); st.set_smooth_group(0)
	var at := func(i: int, s: int, under: bool) -> Vector3:
		var t: float = rows[i]; var u := float(s) / S
		var cut := 0.2 * clampf((t - 0.3) / 0.7, 0.0, 1.0); var a := lerpf(cut, TAU - cut, u)
		var vein := pow(absf(cos(a * V * 0.5)), 10.0) * smoothstep(0.05, 0.3, t) * smoothstep(1.02, 0.7, t)
		var y := h * 0.5 - h * 0.05 * (1.0 - vein) * smoothstep(0.1, 0.5, t) + lip * smoothstep(0.82, 1.0, t) * (1.0 + 0.35 * sin(a * 5.0))
		if under: y -= h * (0.12 + 0.6 * pow(1.0 - t, 1.5) + 0.12 * vein) if t < 1.0 else h * 0.06
		var rr := r * t * (1.0 + 0.018 * sin(a * 7.0 + 1.0) * t)
		return Vector3(cos(a) * rr, y, sin(a) * rr)
	for under in [false, true]:
		for i in rows.size() - 1:
			for s in S:
				for c in ([[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]] if not under else [[0, 0], [1, 1], [1, 0], [0, 0], [0, 1], [1, 1]]):
					var t: float = rows[i + c[0]]; var u := float(s + c[1]) / S; var a := u * TAU
					var vein := pow(absf(cos(a * V * 0.5)), 10.0) * smoothstep(1.02, 0.6, t)
					var col := Color(0.78, 0.86, 0.78).lerp(Color(1.3, 1.18, 1.15), clampf(vein + 0.5 * (1.0 - smoothstep(0.0, 0.2, t)), 0.0, 1.0))
					if t > 0.97: col = Color(1.15, 0.8, 0.7)
					if under: col = Color(1.1, 0.62, 0.7).lerp(col, 0.35)
					st.set_color(col); st.set_uv(Vector2(u, t)); st.add_vertex(at.call(i + c[0], s + c[1], under))
	# the two edges of the notch
	for s: int in [0, S]:
		for i in rows.size() - 1:
			var q := [at.call(i, s, false), at.call(i + 1, s, false), at.call(i + 1, s, true), at.call(i, s, true)]
			for k in ([0, 2, 1, 0, 3, 2] if s == 0 else [0, 1, 2, 0, 2, 3]): st.set_color(Color(1.1, 0.8, 0.7)); st.set_uv(Vector2.ZERO); st.add_vertex(q[k])
	st.generate_normals(); st.index(); return st.commit()

static func _disc(r: float) -> Mesh:
	var c := CylinderMesh.new(); c.top_radius = r; c.bottom_radius = r; c.height = 0.004; c.radial_segments = 32; c.rings = 1; c.cap_bottom = false; return c

## A closed outline (radius, height; clockwise from the inside foot) swept from angle a0 to a1: one stone of a ring, its
## ends drawn in a little so a joint shows between neighbours.
static func _arc(st: SurfaceTool, line: Array, a0: float, a1: float, n: int) -> void:
	var mid := Vector2.ZERO
	for p: Vector2 in line: mid += p / line.size()
	var gap := 0.006 / mid.x; var soft := 0.022 / mid.x; var cuts := [[a0 + gap, 0.9], [a0 + gap + soft, 1.0]]
	for i in range(1, n): cuts.append([lerpf(a0, a1, float(i) / n), 1.0])
	cuts.append([a1 - gap - soft, 1.0]); cuts.append([a1 - gap, 0.9])
	var one := J535._tool(); one.set_smooth_group(0)
	var at := func(c: Array, k: int) -> Vector3:
		var p: Vector2 = mid + (line[k % line.size()] - mid) * Vector2(c[1], c[1]); return Vector3(cos(c[0]) * p.x, p.y, sin(c[0]) * p.x)
	for i in cuts.size() - 1:
		for k in line.size():
			for v in [[0, 0], [0, 1], [1, 1], [0, 0], [1, 1], [1, 0]]: one.set_uv(Vector2(cuts[i + v[0]][0] * mid.x, (k + v[1]) * 0.05)); one.add_vertex(at.call(cuts[i + v[0]], k + v[1]))
	for e in [0, cuts.size() - 1]:
		var hub := Vector3(cos(cuts[e][0]) * mid.x, mid.y, sin(cuts[e][0]) * mid.x)
		for k in line.size():
			for v: Vector3 in ([hub, at.call(cuts[e], k), at.call(cuts[e], k + 1)] if e != 0 else [hub, at.call(cuts[e], k + 1), at.call(cuts[e], k)]): one.set_uv(Vector2.ZERO); one.add_vertex(v)
	one.generate_normals(); one.index(); st.append_from(one.commit(), 0, Transform3D.IDENTITY)

## A round stem through `pts`, `rad` thick at each.
static func _tube(st: SurfaceTool, pts: Array, rad: Array) -> void:
	const S := 10; var one := J535._tool(); one.set_smooth_group(0); var cv := Curve3D.new()
	for i in pts.size():
		var h: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]) / 6.0; cv.add_point(pts[i], -h, h)
	var steps := (pts.size() - 1) * 4; var rings := []
	for i in steps + 1:
		var f := float(i) / 4.0; var k := mini(int(f), pts.size() - 2); var c := cv.sample(k, f - k)
		var d := (cv.sample(k, minf(f - k + 0.05, 1.0)) - cv.sample(k, maxf(f - k - 0.05, 0.0))).normalized()
		var x := d.cross(Vector3.FORWARD if absf(d.z) < 0.8 else Vector3.RIGHT).normalized(); var z := x.cross(d); var ring := []
		for s in S: ring.append(c + (x * cos(TAU * s / S) + z * sin(TAU * s / S)) * lerpf(rad[k], rad[k + 1], f - k))
		rings.append(ring)
	for i in steps:
		for s in S:
			for v in [[0, 0], [0, 1], [1, 1], [0, 0], [1, 1], [1, 0]]: one.set_uv(Vector2(float(s + v[1]) / S, i + v[0])); one.add_vertex(rings[i + v[0]][(s + v[1]) % S])
	one.generate_normals(); one.index(); st.append_from(one.commit(), 0, Transform3D.IDENTITY)
