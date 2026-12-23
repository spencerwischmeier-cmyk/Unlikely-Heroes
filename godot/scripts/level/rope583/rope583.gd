extends RefCounted
## rope583 (PC only, `--no-rope583` leaves it out): the Junkyard kit's wooden and soft pieces up close
## (junkyard/junk_kit.gd): plank bridges (knife-edged boxes between plain sticks, a rope of six straight rods), chains
## (round 5-sided rings), string bulbs (bare balls) and the tarps over junk (a dome on a drum). Now: sawn boards with
## worn edges, splits and nails, posts with a cut top, a laid three-strand rope tied round them, oval links, bulbs in
## sockets, cloth that drapes and folds under two ropes. Same places, sizes, colours, colliders and lights. Thin wires
## stay as they were: aa280 keeps those from flickering far away, and it only knows plain rods.

static var ON: bool = not OS.get_cmdline_user_args().has("--no-rope583") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const Kept := preload("res://scripts/level/load614/load614_mesh.gd")   # o739
const BOARDS := 6

static var _kept := {}

## The Batch shapes this piece draws itself (null: the kit's own).
static func mesh(kind: String) -> Mesh:
	if not ON or kind not in ["link", "bulb583", "cap583"]: return null
	if not _kept.has(kind):
		match kind:
			"link": _kept[kind] = _link()
			"bulb583": _kept[kind] = _turned([Vector2(0.17, 0.62), Vector2(0.2, 0.46), Vector2(0.34, 0.26), Vector2(0.44, 0.1), Vector2(0.48, -0.06), Vector2(0.45, -0.24), Vector2(0.34, -0.4), Vector2(0.18, -0.48), Vector2(0, -0.5)] as Array[Vector2])
			"cap583": _kept[kind] = _turned([Vector2(0, 0.95), Vector2(0.1, 0.94), Vector2(0.13, 0.86), Vector2(0.23, 0.82), Vector2(0.25, 0.76), Vector2(0.22, 0.72), Vector2(0.25, 0.68), Vector2(0.22, 0.64), Vector2(0.25, 0.6), Vector2(0.24, 0.52), Vector2(0.19, 0.5)] as Array[Vector2])
	return _kept[kind]

## A string bulb: the glowing ball as a pear in a socket.
static func bulb(B, xf: Transform3D) -> void:
	if not ON: B.add("ball", "bulb", xf); return
	B.add("bulb583", "bulb", xf); B.add("cap583", "dark", xf)

## Bridge board `i` in place of the box `mi` has.
static func plank(mi: MeshInstance3D, i: int) -> void:
	if not ON: return
	var size: Vector3 = (mi.mesh as BoxMesh).size; var k := "plank%d_%.1f" % [i * 5 % BOARDS, size.x]
	if not _kept.has(k): _kept[k] = _board(Vector3(snappedf(size.x, 0.1), size.y, size.z), i * 5 % BOARDS)
	mi.mesh = _kept[k]

static func post(mi: MeshInstance3D) -> void:
	if not ON: return
	if not _kept.has("post"):
		var st := J535._tool()
		_sweep(st, [[-0.65, 0.092], [-0.3, 0.088], [0.0, 0.08], [0.3, 0.077], [0.6, 0.074], [0.65, 0.052]].map(func(e: Array) -> Array: return _ring(e[0], e[1])))
		_kept["post"] = _made(st)
	mi.mesh = _kept["post"]

## A bridge's hand rope from a to b, looped round the post at each end. False: draw it the old way.
static func rope(host: Node3D, a: Vector3, b: Vector3, sag: float, thick: float, m: Material) -> bool:
	if not ON or thick < 0.025: return false
	var mid := (a + b) * 0.5; var len := a.distance_to(b); var n := clampi(int(len / 0.07), 20, 110)
	var st := J535._tool(); var line: Array[Vector3] = []
	for i in n + 1:
		var u := float(i) / n; line.append(a.lerp(b, u) - mid + Vector3(0, -sag * 4.0 * u * (1.0 - u), 0))
	_laid(st, line, thick)
	for e: Vector3 in [a - mid, b - mid]:
		var coil: Array[Vector3] = []
		for i in 61:
			var t := TAU * i / 20.0; coil.append(e + Vector3(cos(t) * 0.1, (i / 60.0 - 0.5) * 0.15, sin(t) * 0.1))
		_laid(st, coil, thick * 0.85)
	var mi := MeshInstance3D.new(); mi.mesh = _made(st); mi.material_override = m; mi.position = mid
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; host.add_child(mi)
	preload("res://scripts/level/i656/i656_rec.gd").line(mi, a - mid, b - mid, sag, "rope")   # i656: it twangs
	return true

## Cloth over a lump of junk, `size` as in junk_kit.tarp(): it lies on what is under it, folds down the sides, spreads on
## the floor, and two ropes hold it down.
static func tarp(n: Node3D, size: Vector3, cloth: Material, cord: Material) -> bool:
	if not ON: return false
	var key := "rope583 tarp " + var_to_str(size)
	var mi := MeshInstance3D.new(); mi.mesh = Kept.kept(key, _cloth.bind(size)); mi.material_override = cloth; n.add_child(mi)
	var ti := MeshInstance3D.new(); ti.mesh = Kept.kept(key + " ties", _ties.bind(size)); ti.material_override = cord; n.add_child(ti)
	return true

const ROUND := 96
const OUTW := 22
## where the tarp lies: i = 0 (its middle) .. OUTW (its hem), s = 0 .. ROUND round it
static func _lie(size: Vector3) -> Callable:
	var ph := size.x * 7.0 + size.z * 3.0
	var lumps := [[Vector2(-0.2, 0.12), 0.2, 0.2], [Vector2(0.2, -0.1), 0.24, 0.17], [Vector2(0.05, 0.25), 0.16, 0.1]]
	return func(i: float, s: float) -> Vector3:
		var t := i / OUTW; var a := TAU * s / ROUND; var c := cos(a); var d := sin(a)
		var sq := pow(pow(absf(c), 3.6) + pow(absf(d), 3.6), -1.0 / 3.6)                       # a rounded rectangle
		var top := clampf(t / 0.55, 0.0, 1.0); var side := clampf((t - 0.55) / 0.45, 0.0, 1.0)
		var r := 0.4 * top + 0.075 * smoothstep(0.0, 0.5, side) + 0.075 * side * side
		var x := c * sq * r; var z := d * sq * r
		var y := 0.93 - 0.1 * top * top - 0.8 * side + 0.035 * sin(x * 13.0 + ph) * cos(z * 11.0) * (1.0 - side)
		for l: Array in lumps: y += l[2] * exp(-pow(Vector2(x, z).distance_to(l[0]) / l[1], 2.0) * 1.4) * (1.0 - side)
		var fold := (sin(a * 11.0 + ph) + 0.6 * sin(a * 17.0 + 1.7 * ph) + 0.4 * sin(a * 5.0)) * smoothstep(0.35, 1.0, t)
		var out := 1.0 + 0.045 * fold
		y += 0.02 * fold * side
		return Vector3(x * out * size.x, maxf(y * size.y, 0.012 + 0.01 * (fold + 2.0) * side), z * out * size.z)

static func _cloth(size: Vector3) -> Mesh:
	var at := _lie(size); var st := J535._tool(); st.set_smooth_group(0)
	for i in OUTW:
		for s in ROUND:
			for c in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var p: Vector3 = at.call(i + c[0], (s + c[1]) % ROUND); st.set_uv(Vector2(p.x + p.y * 0.3, p.z + p.y * 0.7)); st.add_vertex(p)
	st.generate_normals(); st.index(); st.generate_tangents()
	return st.commit()

static func _ties(size: Vector3) -> Mesh:
	var at := _lie(size); var ties := J535._tool()
	for s: float in [ROUND * 0.115, ROUND * 0.385]:
		var line: Array[Vector3] = []
		for i in range(OUTW, 0, -1): line.append(at.call(i, s) + Vector3(0, 0.02, 0))
		for i in OUTW + 1: line.append(at.call(i, s + ROUND * 0.5) + Vector3(0, 0.02, 0))
		_laid(ties, _even(line, 0.09), 0.02)
	return ties.commit()

## A sawn board lying along x: ends cut a little askew, edges worn round, a split at one end, two nails at each.
static func _board(sz: Vector3, v: int) -> Mesh:
	var g := RandomNumberGenerator.new(); g.seed = 583 + v; var st := J535._tool(); var rows := []; const N := 7
	var skew := g.randf_range(-0.035, 0.035); var bow := g.randf_range(-0.012, 0.012)
	for i in N + 1:
		var u := float(i) / N; var end := i == 0 or i == N; var ring := []; var wide := sz.z * 0.5 - (0.012 if end else 0.0) - g.randf_range(0.0, 0.014); var hi := sz.y * 0.5 - (0.01 if end else 0.0)
		var lift := bow * sin(PI * u) + (g.randf_range(0.0, 0.006) if not end else -0.004)
		for c: Vector2 in [Vector2(1, 0.55), Vector2(0.93, 0.92), Vector2(0.4, 1.0), Vector2(-0.4, 1.0), Vector2(-0.93, 0.92), Vector2(-1, 0.55), Vector2(-1, -0.7), Vector2(-0.94, -1), Vector2(0.94, -1), Vector2(1, -0.7)]:
			ring.append(Vector3((u - 0.5) * sz.x + skew * c.x * (absf(u - 0.5) * 2.0), c.y * hi + (lift if c.y > 0.0 else 0.0), c.x * wide))
		rows.append(ring)
	_sweep(st, rows)
	for e: float in [-1.0, 1.0]:
		for z: float in [-0.13, 0.12]: J535._bolt(st, Vector3(e * (sz.x * 0.5 - 0.17), sz.y * 0.5 - 0.002, z + g.randf_range(-0.02, 0.02)), 0.016, 0.008, Vector3.UP)
	return _made(st)

static func _ring(y: float, r: float) -> Array:
	var out := []
	for s in 9:
		var a := TAU * s / 9.0; out.append(Vector3(cos(a) * r * (1.0 + 0.05 * sin(s * 2.4)), y, sin(a) * r))
	return out

## Joins closed rings of corners into a flat-sided solid with closed ends.
static func _sweep(st: SurfaceTool, rows: Array) -> void:
	var mids := rows.map(func(r: Array) -> Vector3: return r.reduce(func(s: Vector3, p: Vector3) -> Vector3: return s + p, Vector3.ZERO) / r.size())
	for i in rows.size() - 1:
		var n: int = rows[i].size()
		for s in n:
			var q := [rows[i][s], rows[i][(s + 1) % n], rows[i + 1][(s + 1) % n], rows[i + 1][s]]
			J535._face(st, q, (q[0] + q[1] + q[2] + q[3]) * 0.25 - (mids[i] + mids[i + 1]) * 0.5)
	J535._face(st, rows[0], mids[0] - mids[1]); J535._face(st, rows[-1], mids[-1] - mids[-2])

## Rope laid from three strands along `line`.
static func _laid(st: SurfaceTool, line: Array[Vector3], r: float) -> void:
	const S := 9; var one := J535._tool(); one.set_smooth_group(0); var rings := []; var gone := 0.0
	var side := (line[1] - line[0]).cross(Vector3.UP if absf((line[1] - line[0]).normalized().y) < 0.9 else Vector3.RIGHT).normalized()
	for i in line.size():
		var d := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized(); side = (side - d * d.dot(side)).normalized(); var up := side.cross(d)
		if i > 0: gone += line[i].distance_to(line[i - 1])
		var ring := []
		for s in S:
			var a := TAU * s / S; ring.append(line[i] + (side * cos(a) + up * sin(a)) * r * (0.8 + 0.28 * absf(cos(1.5 * (a + gone / (r * 3.4))))))
		rings.append(ring)
	for i in line.size() - 1:
		for s in S:
			for v in [[0, 0], [0, 1], [1, 1], [0, 0], [1, 1], [1, 0]]: one.set_uv(Vector2(float(s + v[1]) / S, (i + v[0]) * 0.1)); one.add_vertex(rings[i + v[0]][(s + v[1]) % S])
	one.generate_normals(); one.index(); st.append_from(one.commit(), 0, Transform3D.IDENTITY)

## The same line in steps of about `step`.
static func _even(line: Array[Vector3], step: float) -> Array[Vector3]:
	var cv := Curve3D.new(); cv.bake_interval = step
	for p in line: cv.add_point(p)
	var n := int(cv.get_baked_length() / step); var out: Array[Vector3] = []
	for i in n + 1: out.append(cv.sample_baked(cv.get_baked_length() * i / n))
	return out

## `line` (radius, height; top to bottom) spun about y in 14 smooth sides.
static func _turned(line: Array[Vector2]) -> Mesh:
	const S := 14; var st := J535._tool(); st.set_smooth_group(0)
	for i in line.size() - 1:
		for s in S:
			for c in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var p := line[i + c[0]]; var a: float = TAU * ((s + c[1]) % S) / S; st.set_uv(Vector2(float(s) / S, p.y)); st.add_vertex(Vector3(cos(a) * p.x, p.y, sin(a) * p.x))
	st.generate_normals(); st.index(); return st.commit()

## One oval link lying in the xz plane, 0.22 long: the next one hangs 0.17 further on.
static func _link() -> Mesh:
	var line: Array[Vector3] = []; const N := 16
	for i in N:
		var a := TAU * i / N; line.append(Vector3(cos(a) * 0.045, 0, sin(a) * 0.045 + signf(sin(a)) * 0.04 * minf(1.0, absf(sin(a)) * 4.0)))
	var st := J535._tool(); st.set_smooth_group(0); const S := 6
	for i in N:
		for s in S:
			for v in [[0, 0], [1, 1], [0, 1], [0, 0], [1, 0], [1, 1]]:
				var k: int = (i + v[0]) % N; var d := (line[(k + 1) % N] - line[(k + N - 1) % N]).normalized(); var out := Vector3(d.z, 0, -d.x); var a: float = TAU * (s + v[1]) / S
				st.set_uv(Vector2(float(s) / S, float(i) / N)); st.add_vertex(line[k] + (out * cos(a) + Vector3.UP * sin(a)) * 0.025)
	st.generate_normals(); st.index(); return st.commit()

static func _made(st: SurfaceTool) -> Mesh:
	st.index(); var m := st.commit(); m.set_meta("made556", true); return m      # junk556: the Junkyard's worn finish takes it
