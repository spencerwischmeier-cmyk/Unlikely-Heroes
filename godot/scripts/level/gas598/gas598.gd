extends RefCounted
## gas598 (`--no-gas598` leaves it out; PC only): the balloon barge's gas envelope (rt_barge_envelope), which Vesk stands
## right under on the barge. It was a sixteen-sided drum with square boards for fins, hoops that sank into the cloth and
## lines that stopped short of it. Now: sixteen bulging panels, load tapes that lie on the cloth, lines sewn on with a
## patch, fins on ribs, a cap on the nose, pennants that curl. Each surface keeps its place, size, colour, material and order.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-gas598") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const P596 := preload("res://scripts/level/posy596/posy596.gd")
const MID := Vector3(0, 15, 0)
const R := 3.4      # round
const L := 6.5      # nose to middle
const PANELS := 16
const BANDS := 12
static var _made: Mesh

static func shape(path: String, old: Mesh) -> Mesh:
	if not ON or old == null or not path.contains("rt_barge_envelope") or old.get_surface_count() != 9: return old
	if _made == null:
		var s := P596.Parts.new(9, 598)
		for b in BANDS: _band(s.solid[b % 2], b)
		_nose(s.solid[2]); _fins(s); _rigging(s)
		J535._box(s.solid[5], Vector3(0.2, 0.2, 9.0), Vector3(0, 11.1, 0), 0.03)
		for z: float in [-4.45, 4.45]: J535._box(s.solid[5], Vector3(0.24, 0.24, 0.1), Vector3(0, 11.1, z), 0.03)
		for i in 12: _pennant(s.solid[[6, 7, 0, 8][i % 4]], -4.2 + i * 0.76, i)
		_made = s.mesh(old); P596._shadows(old, _made)
	return _made

## How far out the cloth stands at `a` round the envelope: a panel bulges between its two seams.
static func _puff(a: float) -> float: return 1.0 - 0.03 * pow(absf(cos(a * PANELS * 0.5)), 5.0)

## A point of the cloth `z` along the envelope and `a` round it, `out` metres off it.
static func _on(z: float, a: float, out := 0.0) -> Vector3:
	var r := R * sqrt(maxf(0.0, 1.0 - z * z / (L * L))) * _puff(a) + out
	return MID + Vector3(sin(a) * r, cos(a) * r, z)

static func _out(z: float, a: float) -> Vector3: return Vector3(sin(a) / R, cos(a) / R, z / (L * L) * R / maxf(0.2, sqrt(maxf(0.0, 1.0 - z * z / (L * L)))) ).normalized()

## One dyed band of cloth, tail bands and nose bands closing to a point.
static func _band(st: SurfaceTool, b: int) -> void:
	var around := PANELS * 6; var rows := 8 if b in [0, BANDS - 1] else 4
	var ps := PackedVector3Array(); var ns := PackedVector3Array(); var uv := PackedVector2Array(); var ix := PackedInt32Array()
	var f0 := acos(1.0 - 2.0 * b / BANDS); var f1 := acos(1.0 - 2.0 * (b + 1) / BANDS)
	for i in rows + 1:
		var f := lerpf(f0, f1, float(i) / rows); var z := -L * cos(f); var r := R * sin(f)
		for j in around + 1:
			var a := TAU * j / around; var s := _puff(a); var e := Vector3(sin(a), cos(a), 0); var t := Vector3(cos(a), -sin(a), 0)
			var ds := (_puff(a + 0.01) - _puff(a - 0.01)) / 0.02
			ps.append(MID + e * r * s + Vector3(0, 0, z)); ns.append(((e - t * ds / s) * sin(f) - Vector3(0, 0, R / L * cos(f) * s) + Vector3(0, 0, -0.0001 * cos(f))).normalized()); uv.append(Vector2(a * R, z))
			if i < rows and j < around:
				var k := i * (around + 1) + j; ix.append_array([k, k + 1, k + around + 1, k + 1, k + around + 2, k + around + 1])
	var q := []; q.resize(Mesh.ARRAY_MAX); q[Mesh.ARRAY_VERTEX] = ps; q[Mesh.ARRAY_NORMAL] = ns; q[Mesh.ARRAY_TEX_UV] = uv; q[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q); st.append_from(m, 0, Transform3D.IDENTITY)

static func _nose(st: SurfaceTool) -> void:
	st.append_from(P596._lathe([Vector2(0, 6.78), Vector2(0.09, 6.77), Vector2(0.13, 6.71), Vector2(0.09, 6.64), Vector2(0.1, 6.6), Vector2(0.3, 6.56), Vector2(0.56, 6.46), Vector2(0.62, 6.43), Vector2(0.6, 6.38), Vector2(0, 6.3)]), 0, Transform3D(Basis(Vector3.RIGHT, -PI / 2), MID))

## Four tail fins: a skin stretched over an edge tube, fat at the root, with three ribs showing.
static func _fins(s) -> void:
	var line := [Vector2(4.5, 2.2), Vector2(5.2, 2.36), Vector2(5.75, 2.42), Vector2(6.25, 2.4), Vector2(6.62, 2.26), Vector2(6.8, 1.95), Vector2(6.82, 1.4), Vector2(6.78, 0.8), Vector2(6.55, 0.3), Vector2(6.1, 0.3), Vector2(5.0, 1.6)]
	var one := P596.Parts.new(1, 0); var skin: SurfaceTool = one.solid[0]; var mid := Vector2(5.95, 1.55); var face := J535._tool()
	for k: float in [1.0, -1.0]:
		for i in line.size():
			for ring in 4:
				var q := []; var a: Vector2 = line[i]; var b: Vector2 = line[(i + 1) % line.size()]
				for c in [[a, ring], [b, ring], [b, ring + 1], [a, ring + 1]]:
					var t: float = c[1] / 4.0; var p: Vector2 = (c[0] as Vector2).lerp(mid, t); var o := ((c[0] as Vector2) - mid) * (1.0 - t)
					q.append([Vector3(k * (0.03 + 0.09 * sqrt(1.0 - (1.0 - t) * (1.0 - t))), p.y, p.x), Vector3(k * (0.45 + t), o.y * 0.35, o.x * 0.35).normalized()])
				var turn := ((q[1][0] - q[0][0]) as Vector3).cross(q[2][0] - q[0][0]).x * k > 0.0
				for w: int in ([0, 2, 1, 0, 3, 2] if turn else [0, 1, 2, 0, 2, 3]):
					face.set_normal(q[w][1]); face.set_uv(Vector2(q[w][0].z, q[w][0].y)); face.add_vertex(q[w][0])
	face.index(); skin.append_from(face.commit(), 0, Transform3D.IDENTITY)
	var rim := []; var rad := []
	for p: Vector2 in line.slice(0, 9): rim.append(Vector3(0, p.y, p.x)); rad.append(0.045)
	one.stem(0, rim, rad, 8)
	for k: float in [1.0, -1.0]:
		for z: float in [5.35, 5.9, 6.4]:
			var root := R * sqrt(maxf(0.0, 1.0 - z * z / (L * L))) - 0.05; one.stem(0, [Vector3(k * 0.06, root, z), Vector3(k * 0.125, lerpf(root, 2.36, 0.45), z + 0.03), Vector3(k * 0.03, 2.36, z + 0.06)], [0.022, 0.022, 0.018], 6)
	skin.index(); var m := skin.commit()
	(s.solid[3] as SurfaceTool).append_from(P596._lathe([Vector2(0, 6.62), Vector2(0.16, 6.61), Vector2(0.3, 6.57), Vector2(0.46, 6.49), Vector2(0.52, 6.44), Vector2(0.5, 6.4), Vector2(0, 6.3)]), 0, Transform3D(Basis(Vector3.RIGHT, PI / 2), MID))      # where the fins meet
	for i in 4: (s.solid[3] as SurfaceTool).append_from(m, 0, Transform3D(Basis(Vector3.BACK, i * PI / 2), MID))

## Load tapes round the cloth, the lines from the beam up to them, the four long ropes down to the deck, and lashings.
static func _rigging(s) -> void:
	var rope: SurfaceTool = s.solid[4]
	for z: float in [-3.5, 0.0, 3.5]:
		var one := J535._tool(); var n := PANELS * 6
		for j in n:
			for w in [[-0.09, 0.004, -0.075, 0.022], [-0.075, 0.022, 0.075, 0.022], [0.075, 0.022, 0.09, 0.004]]:
				for v in [[j, 0], [j + 1, 1], [j, 1], [j, 0], [j + 1, 0], [j + 1, 1]]:
					var a: float = TAU * v[0] / n; var at: float = z + w[v[1] * 2]
					one.set_normal(_out(z, a)); one.set_uv(Vector2(a * R, at)); one.add_vertex(_on(at, a, w[v[1] * 2 + 1]))
		one.index(); rope.append_from(one.commit(), 0, Transform3D.IDENTITY)
	for z: float in [-3.5, -1.75, 0.0, 1.75, 3.5]:
		for k: float in [1.0, -1.0]:
			var a := PI - k * 0.42; var p := _on(z, a, 0.01); var foot := Vector3(k * 0.1, 11.16, z * 1.12)
			s.stem(4, [foot, foot.lerp(p, 0.5) + Vector3(k * 0.02, -0.03, 0), p], [0.022, 0.022, 0.022], 6)
			var y := _out(z, a); var x := Vector3.BACK.slide(y).normalized()
			rope.append_from(P596._lathe([Vector2(0, 0.03), Vector2(0.05, 0.028), Vector2(0.13, 0.016), Vector2(0.15, 0.0), Vector2(0, -0.02)]), 0, Transform3D(Basis(x, y, x.cross(y)), p))
		_lash(s, z * 1.12, 3)
	for z: float in [1.0, -1.0]:
		for x: float in [1.0, -1.0]: s.stem(4, [Vector3(x * 3.55, 0.6, z * 5.6), Vector3(x * 1.8, 5.78, z * 5.0), Vector3(x * 0.1, 11.1, z * 4.3)], [0.032, 0.032, 0.032], 6)
		_lash(s, z * 4.3, 6)

## `n` turns of rope round the beam at `z`.
static func _lash(s, z: float, n: int) -> void:
	for i in n:
		var pts := []; var rad := []
		for c in [Vector2(1, 0), Vector2(1, 1), Vector2(0, 1), Vector2(-1, 1), Vector2(-1, 0), Vector2(-1, -1), Vector2(0, -1), Vector2(1, -1), Vector2(1, 0)]:
			var p: Vector2 = c * (0.115 if absf(c.x) + absf(c.y) < 1.5 else 0.104); pts.append(Vector3(p.x, 11.1 + p.y, z + (i - (n - 1) * 0.5) * 0.045)); rad.append(0.022)
		s.stem(4, pts, rad, 6)

## A pennant with a notched end, curling a little, seen from both sides.
static func _pennant(st: SurfaceTool, z: float, i: int) -> void:
	var one := J535._tool(); var at := func(u: float, v: float) -> Vector3:
		var bend := 0.05 * sin(v * 3.6 + u * 2.4 + i * 1.7) * v
		return Vector3(bend, 11.0 - 0.4 * v * (1.0 - 0.24 * (1.0 - absf(u)) * v), z + u * 0.15)
	for k: float in [1.0, -1.0]:
		for a in 4:
			for b in 5:
				var q := []
				for c in [[a, b], [a + 1, b], [a + 1, b + 1], [a, b + 1]]: q.append(Vector2(c[0] / 2.0 - 1.0, c[1] / 5.0))
				for v in ([0, 2, 1, 0, 3, 2] if k > 0.0 else [0, 1, 2, 0, 2, 3]):
					var u: Vector2 = q[v]; var p: Vector3 = at.call(u.x, u.y); var n: Vector3 = (at.call(u.x, u.y - 0.05) - at.call(u.x, u.y + 0.05)).cross(at.call(u.x - 0.05, u.y) - at.call(u.x + 0.05, u.y)).normalized()
					if n.x * k < 0.0: n = -n
					one.set_normal(n); one.set_uv(Vector2(p.z, p.y)); one.add_vertex(p + Vector3(k * 0.003, 0, 0))
	one.index(); st.append_from(one.commit(), 0, Transform3D.IDENTITY)
	J535._rod(st, Vector3(0, 10.995, z - 0.15), Vector3(0, 10.995, z + 0.15), 0.01)
