extends RefCounted
## cap584 (2026-12-22): far versions for plain capsules and rings (CapsuleMesh, TorusMesh), on top of sph557's. `--no-cap584` = off. PC only.
## Made in code they are 3,456 and 4,096 triangles unless told otherwise: every butterfly in the gardens had a body of 3,456, 15 cm long.
## sph557.gd finds them and fills them in as it does spheres. Their far versions don't come from the engine's simplifier, which tears
## thin rings up: they are the same shape with every second, fourth, .. row and column, on the very same vertices. A version is
## used once the most it can differ from the full shape is well under the player's detail setting (0.4 pixel on High).
const L511 := preload("res://scripts/level/lod511/lod511.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-cap584")
const MIN_TRIS := 300
const STRICT := 2.5         # a version is used once it is this many times closer to the full shape than the rule asks (0.4 pixel): at 1 the big rings showed corners

static func takes(m: PrimitiveMesh) -> bool: return ON and (m is CapsuleMesh or m is TorusMesh)

static func big_enough(m: PrimitiveMesh) -> bool:
	if m is CapsuleMesh: return m.radius > 0.0 and m.height > 0.0 and m.radial_segments * (m.rings + 1) * 6 >= MIN_TRIS
	return m.inner_radius < m.outer_radius and m.inner_radius > 0.0 and m.rings * m.ring_segments * 2 >= MIN_TRIS

static func key(m: PrimitiveMesh) -> Array:
	if m is CapsuleMesh: return ["capsule", m.radius, m.height, m.radial_segments, m.rings]
	return ["torus", m.inner_radius, m.outer_radius, m.rings, m.ring_segments]

## [vertices, {error: indices}] of one size (runs on worker threads)
static func make(k: Array) -> Array:
	var a := capsule(k[1], k[2], k[3], k[4]) if k[0] == "capsule" else torus(k[1], k[2], k[3], k[4])
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var full := L511.area(v, a[Mesh.ARRAY_INDEX]); var lods := {}
	var last: int = a[Mesh.ARRAY_INDEX].size()
	for l in range(1, 6):
		var ix: PackedInt32Array; var err: float
		if k[0] == "capsule":
			var cols := maxi(k[3] >> l, 6); var rows := maxi((k[4] + 1) >> l, 2)
			if cols > k[3] or rows > k[4] + 1: break
			ix = _capsule_ix(k[3], k[4], cols, rows, 1)
			err = k[1] * (_dent(k[3], cols, TAU) + _dent(k[4] + 1, rows, PI * 0.5))
		else:
			var round_ := maxi(k[3] >> l, 8); var tube := maxi(k[4] >> l, mini(k[4], 6))
			if round_ > k[3] or tube > k[4]: break
			ix = _torus_ix(k[3], k[4], round_, tube)
			err = k[2] * _dent(k[3], round_, TAU) + (k[2] - k[1]) * 0.5 * _dent(k[4], tube, TAU)
		if ix.size() >= last or L511.area(v, ix) < full * L511.KEEP: break
		last = ix.size(); lods[err * STRICT] = ix
	return [a, lods]

## how deep a straight piece cuts into a circle of radius 1 when `keep` of `n` steps over `arc` are left (the longest piece counts)
static func _dent(n: int, keep: int, arc: float) -> float: return 1.0 - cos(arc * ceilf(float(n) / keep) / n * 0.5)
static func _at(i: int, n: int, keep: int) -> int: return i * n / keep

## CapsuleMesh's own vertices: three bands (top, side, bottom) of rings + 2 rows each (cap584_check.gd compares them with the engine's)
static func capsule(r: float, h: float, seg: int, rings: int) -> Array:
	var V := PackedVector3Array(); var N := PackedVector3Array(); var T := PackedFloat32Array(); var U := PackedVector2Array()
	for band in 3:
		for j in rings + 2:
			var v := float(j) / (rings + 1)
			var w := 1.0; var y := 0.0; var up := 0.0
			if band == 1: up = (h * 0.5 - r) - (h - 2.0 * r) * v
			else:
				var ang := 0.5 * PI * (v + (1.0 if band == 2 else 0.0))
				w = sin(ang); y = cos(ang); up = (h * 0.5 - r) * (1.0 if band == 0 else -1.0)
			for i in seg + 1:
				var u := float(i) / seg
				var x := -sin(u * TAU) if i < seg else 0.0; var z := cos(u * TAU) if i < seg else 1.0
				V.append(Vector3(x * w * r, y * r + up, -z * w * r)); N.append(Vector3(x * w, y, -z * w).normalized())
				T.append(-z); T.append(0.0); T.append(-x); T.append(1.0); U.append(Vector2(u, (band + v) / 3.0))
	return _arrays(V, N, T, U, _capsule_ix(seg, rings, seg, rings + 1, rings + 1))

static func _capsule_ix(seg: int, rings: int, cols: int, rows: int, side: int) -> PackedInt32Array:
	var I := PackedInt32Array(); var n := rings + 1; var w := seg + 1
	for band in 3:
		var keep := side if band == 1 else rows
		for j in range(1, keep + 1):
			var up := (band * (n + 1) + _at(j - 1, n, keep)) * w; var lo := (band * (n + 1) + _at(j, n, keep)) * w
			for i in range(1, cols + 1):
				var p := _at(i - 1, seg, cols); var q := _at(i, seg, cols)
				for x in [up + p, up + q, lo + p, up + q, lo + q, lo + p]: I.append(x)
	return I

## TorusMesh's own vertices: rings + 1 rounds of ring_segments + 1
static func torus(inner: float, outer: float, rings: int, seg: int) -> Array:
	var V := PackedVector3Array(); var N := PackedVector3Array(); var T := PackedFloat32Array(); var U := PackedVector2Array()
	var r := (outer - inner) * 0.5
	for i in rings + 1:
		var a := float(i) / rings * TAU if i < rings else 0.0
		var out := Vector3(-sin(a), 0, -cos(a))
		for j in seg + 1:
			var b := float(j) / seg * TAU if j < seg else 0.0
			var nk := out * -cos(b) + Vector3(0, sin(b), 0)
			V.append(out * (inner + r) + nk * r); N.append(nk)
			T.append(-cos(a)); T.append(0.0); T.append(sin(a)); T.append(1.0); U.append(Vector2(float(i) / rings, float(j) / seg))
	return _arrays(V, N, T, U, _torus_ix(rings, seg, rings, seg))

static func _torus_ix(rings: int, seg: int, round_: int, tube: int) -> PackedInt32Array:
	var I := PackedInt32Array(); var w := seg + 1
	for i in range(1, round_ + 1):
		var prev := _at(i - 1, rings, round_) * w; var this := _at(i, rings, round_) * w
		for j in range(1, tube + 1):
			var p := _at(j - 1, seg, tube); var q := _at(j, seg, tube)
			for x in [this + p, prev + q, prev + p, this + p, this + q, prev + q]: I.append(x)
	return I

static func _arrays(V: PackedVector3Array, N: PackedVector3Array, T: PackedFloat32Array, U: PackedVector2Array, I: PackedInt32Array) -> Array:
	var a := []; a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = V; a[Mesh.ARRAY_NORMAL] = N; a[Mesh.ARRAY_TANGENT] = T; a[Mesh.ARRAY_TEX_UV] = U; a[Mesh.ARRAY_INDEX] = I
	return a
