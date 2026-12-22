extends RefCounted
## g647 (`--no-g647` = off, PC only): the Junkyard's scrap up close. Its surface was soft blotches: now paint chips have an edge,
## rust is scaly and runs, plates are scratched (shaders/g647/scrap.gdshader). The two commonest pieces in every pile, the plate and
## the block, were a blank sheet and a blank box: now a pressed, torn body panel and a battered machine housing with vents and hatches.
## Same places, outer sizes, colours and colliders, and no more triangles than before.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g647")

static func on() -> bool:
	return ON and Device.tier() == "pc" and not Device.lite()

static func shader() -> String:
	return "res://shaders/g647/scrap.gdshader" if on() else "res://shaders/scrap.gdshader"

## a piece of our own shape, or null: junk_kit keeps its own. `old` is the piece it stands in for
static func mesh(kind: String, old: Mesh) -> Mesh:
	if not on() or not kind in ["plate", "block", "beam", "pipe", "drum", "gear", "nut"]: return null
	if kind != "plate" and kind != "block": return _dirt(old)
	var p := Piece.new()
	if kind == "plate": _plate(p)
	else: _block(p)
	return _finish(p.done(), old)

## The model's baked dirt was upside down (the export flips that channel): clean in the corners and round the bolts, fully dirty on every
## open face. Turned round, with the open faces left nearly as dirty as they were, so the scrap keeps its dark, rusty look.
const SOIL := 0.84                           # dirt on an open face (it was about 0.95); corners go to 1
static func _dirt(old: Mesh) -> Mesh:
	if old == null or old.get_surface_count() != 1: return null
	var arr := old.surface_get_arrays(0)
	if arr[Mesh.ARRAY_TEX_UV2] == null: return null
	var w: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
	for i in w.size(): w[i].y = lerpf(1.0, SOIL, clampf(w[i].y, 0.0, 1.0))
	arr[Mesh.ARRAY_TEX_UV2] = w
	return _finish(arr, old)

static func _finish(arr: Array, old: Mesh) -> Mesh:
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, old.surface_get_material(0) if old else null, "scrap")
	im.generate_lods(60.0, 0.0, [])
	return im.get_mesh()

## triangles with the scrap shader's wear in UV2 (x = worn edge, y = dirt in the corners)
class Piece:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array(); var w := PackedVector2Array(); var ix := PackedInt32Array()
	var bend := Callable()                  # moves every corner (dents)
	func vert(p: Vector3, nr: Vector3, wear: Vector2) -> int:
		var a := nr.abs()
		uv.append(Vector2(p.x, p.z) if a.y >= a.x and a.y >= a.z else (Vector2(p.z, p.y) if a.x > a.z else Vector2(p.x, p.y)))
		v.append(p); n.append(nr.normalized()); w.append(wear)
		return v.size() - 1
	func tri(i: int, j: int, k: int) -> void:      # front = the side the normals point to
		var front := (v[k] - v[i]).cross(v[j] - v[i]).dot(n[i] + n[j] + n[k]) >= 0.0
		ix.append(i); ix.append(j if front else k); ix.append(k if front else j)
	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, nr: Vector3, wa := Vector2.ZERO, wb := Vector2.ZERO, wc := Vector2.ZERO, wd := Vector2.ZERO) -> void:
		var i := vert(a, nr, wa)
		vert(b, nr, wb); vert(c, nr, wc); vert(d, nr, wd)
		tri(i, i + 1, i + 2); tri(i, i + 2, i + 3)
	## a low six-sided rivet or bolt head
	func rivet(at: Vector3, out: Vector3, r: float, h: float) -> void:
		var a := out.cross(Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT).normalized(); var b := out.cross(a)
		var top := vert(at + out * h, out, Vector2(0.75, 0))
		for i in 6:
			var d := a * cos(TAU * i / 6.0) + b * sin(TAU * i / 6.0)
			vert(at + d * r * 0.7 + out * h * 0.9, out + d * 0.5, Vector2(0.6, 0)); vert(at + d * r, d + out * 0.3, Vector2(0, 0.9))
		for i in 6:
			var p := top + 1 + i * 2; var q := top + 1 + ((i + 1) % 6) * 2
			tri(top, p, q); tri(p, p + 1, q + 1); tri(p, q + 1, q)
	func done() -> Array:
		if bend.is_valid():
			for i in v.size(): v[i] = bend.call(v[i])
		for i in w.size(): w[i] = Vector2(w[i].x * 0.8, lerpf(SOIL, 1.0, w[i].y))
		var arr := []; arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_TEX_UV2] = w; arr[Mesh.ARRAY_INDEX] = ix
		var st := SurfaceTool.new(); st.create_from_arrays(arr); st.generate_tangents()
		return st.commit_to_arrays()

const PX := [-0.5, -0.43, -0.37, -0.2, 0.0, 0.2, 0.37, 0.43, 0.5]
const PZ := [-0.5, -0.43, -0.31, -0.26, -0.17, -0.12, 0.12, 0.17, 0.26, 0.31, 0.43, 0.5]

## the pressed sheet's height: two raised beads, edges folded down, one corner bent up, a slight buckle. Its face stays near the old plate's
## (3.5 cm up): the ones lying in the yard are tilted, and lower down the ground came through them
static func _sheet(x: float, z: float) -> float:
	var bead := (1.0 - smoothstep(0.045, 0.095, absf(absf(z) - 0.215))) * (1.0 - smoothstep(0.36, 0.44, absf(x)))
	var lift := pow(maxf(0.0, x + z - 0.45), 2.0) * 0.28
	return 0.034 + bead * 0.032 - 0.02 * smoothstep(0.42, 0.5, absf(x)) + lift + 0.012 * sin(x * 7.0 + z * 4.0) + 0.02 * (x * z)

static func _plate(p: Piece) -> void:
	var at := func(i: int, j: int) -> Vector2:
		var q := Vector2(PX[i], PZ[j])
		# a bite torn out of one corner, and a ragged edge next to it
		if i <= 2 and j <= 2: q += Vector2([0.17, 0.12, 0.05][i] * [1.0, 0.75, 0.2][j], [0.2, 0.09, 0.02][j] * [1.0, 0.7, 0.35][i])
		elif i == 0: q.x += [0.0, 0.0, 0.0, 0.035, 0.0, 0.02, 0.0, 0.0, 0.03, 0.0, 0.0, 0.0][j]
		return q
	const T := 0.04
	var nx := PX.size(); var nz := PZ.size()
	for side: float in [1.0, -1.0]:
		var first := p.v.size()
		for j in nz: for i in nx:
			var q: Vector2 = at.call(i, j)
			var y := _sheet(q.x, q.y)
			var g := Vector3(_sheet(q.x - 0.02, q.y) - _sheet(q.x + 0.02, q.y), 0.04, _sheet(q.x, q.y - 0.02) - _sheet(q.x, q.y + 0.02))
			var rim := i == 0 or j == 0 or i == nx - 1 or j == nz - 1
			var bead := absf(absf(q.y) - 0.215)
			var e := 0.95 if rim else (0.5 if bead < 0.06 and absf(q.x) < 0.38 else 0.08)
			var c := 0.45 if bead > 0.08 and bead < 0.11 and absf(q.x) < 0.4 else 0.0
			p.vert(Vector3(q.x, y - (0.0 if side > 0.0 else T), q.y), g * side, Vector2(e, c))
		for j in nz - 1: for i in nx - 1:
			var k := first + j * nx + i
			p.tri(k, k + 1, k + nx + 1); p.tri(k, k + nx + 1, k + nx)
	# the cut edge all round
	var ring: Array[Vector2] = []
	for i in nx - 1: ring.append(at.call(i, 0))
	for j in nz - 1: ring.append(at.call(nx - 1, j))
	for i in range(nx - 1, 0, -1): ring.append(at.call(i, nz - 1))
	for j in range(nz - 1, 0, -1): ring.append(at.call(0, j))
	for i in ring.size():
		var a := ring[i]; var b := ring[(i + 1) % ring.size()]
		var out := Vector3(b.y - a.y, 0, a.x - b.x)
		var ya := _sheet(a.x, a.y); var yb := _sheet(b.x, b.y)
		var e := Vector2(0.95, 0)
		p.quad(Vector3(a.x, ya, a.y), Vector3(b.x, yb, b.y), Vector3(b.x, yb - T, b.y), Vector3(a.x, ya - T, a.y), out, e, e, e, e)
	for s: float in [-1.0, 1.0]:
		for k in 5:
			var x := -0.34 + 0.17 * k; var z := 0.385 * s
			if s < 0.0 and k == 0: continue
			p.rivet(Vector3(x, _sheet(x, z) - 0.002, z), Vector3.UP, 0.022, 0.014)

## one side of the housing, seen from outside: u right, w up, o out. A chamfered frame round a sunk panel
static func _side(p: Piece, o: Vector3, u: Vector3, w: Vector3, kind: int) -> void:
	const H := 0.5; const C := 0.03; const F := 0.1; const D := 0.05
	var at := func(a: float, b: float, d: float) -> Vector3: return o * (H - d) + u * a + w * b
	var worn := Vector2(0.9, 0); var flat := Vector2(0.12, 0.0); var dirt := Vector2(0.0, 0.8)
	for k in 4:
		var e: Vector2 = [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1)][k]; var f := Vector2(-e.y, e.x)
		var pt := func(al: float, ac: float, d: float) -> Vector3:
			var q := e * al + f * ac
			return at.call(q.x, q.y, d)
		var ou := H - C; var inn := H - F
		p.quad(pt.call(ou, -ou, 0), pt.call(ou, ou, 0), pt.call(inn, inn, 0), pt.call(inn, -inn, 0), o, worn, worn, flat, flat)
		var tow := -(u * e.x + w * e.y)
		p.quad(pt.call(inn, -inn, 0), pt.call(inn, inn, 0), pt.call(inn - 0.015, inn - 0.015, D), pt.call(inn - 0.015, -inn + 0.015, D), tow + o * 0.4, Vector2(0.7, 0), Vector2(0.7, 0), dirt, dirt)
	var r := H - F - 0.015
	if kind == 0:                            # louvres over a dark gap
		p.quad(at.call(-r, -r, D + 0.03), at.call(r, -r, D + 0.03), at.call(r, r, D + 0.03), at.call(-r, r, D + 0.03), o, dirt, dirt, dirt, dirt)
		for i in 6:
			var b := -r + (i + 0.5) * r / 3.0; var g := r / 3.0
			var sl := Vector2(0.75, 0); var dk := Vector2(0, 0.9)
			var x1 := r if i != 3 else r * 0.45          # one slat has snapped off short
			p.quad(at.call(-r, b - g * 0.42, 0.012), at.call(x1, b - g * 0.42, 0.012), at.call(x1, b + g * 0.4, D + 0.028), at.call(-r, b + g * 0.4, D + 0.028), o + w * 0.55, sl, sl, dk, dk)
			p.quad(at.call(-r, b - g * 0.42, 0.012), at.call(x1, b - g * 0.42, 0.012), at.call(x1, b - g * 0.42, D + 0.028), at.call(-r, b - g * 0.42, D + 0.028), -w, sl, sl, dk, dk)
		return
	p.quad(at.call(-r, -r, D), at.call(r, -r, D), at.call(r, r, D), at.call(-r, r, D), o, dirt, dirt, dirt, dirt)
	if kind == 1:                            # a bolted hatch, off centre, and a handle
		_slab(p, at.call(-0.06, 0.03, D), u, w, o, Vector3(0.52, 0.54, 0.03))
		for q in [Vector2(-0.28, -0.2), Vector2(0.16, -0.2), Vector2(-0.28, 0.26), Vector2(0.16, 0.26)]: p.rivet(at.call(q.x, q.y, D - 0.03), o, 0.026, 0.016)
		_slab(p, at.call(0.05, 0.03, D - 0.03), u, w, o, Vector3(0.035, 0.24, 0.028))
	else:                                    # three ribs and a round flange
		for i in 2: _slab(p, at.call(-0.3 + 0.16 * i, 0.0, D), u, w, o, Vector3(0.05, 0.7, 0.028))
		_slab(p, at.call(0.16, -0.26, D), u, w, o, Vector3(0.3, 0.05, 0.028))
		var c: Vector3 = at.call(0.16, 0.1, D - 0.04)
		var rim := []
		for i in 14:
			var d := u * cos(TAU * i / 14.0) + w * sin(TAU * i / 14.0)
			rim.append([d, p.vert(c + d * 0.17, o, Vector2(0.9, 0)), p.vert(c + d * 0.1, o, Vector2(0.5, 0)), p.vert(c + d * 0.1 - o * 0.04, o, Vector2(0, 1)), p.vert(c + d * 0.17, d, Vector2(0.9, 0)), p.vert(c + d * 0.17 - o * 0.04, d, Vector2(0, 0.8))])
		var hub := p.vert(c - o * 0.04, o, Vector2(0, 1))
		for i in 14:
			var a: Array = rim[i]; var b: Array = rim[(i + 1) % 14]
			p.tri(a[1], b[1], b[2]); p.tri(a[1], b[2], a[2]); p.tri(a[4], b[4], b[5]); p.tri(a[4], b[5], a[5]); p.tri(hub, a[3], b[3]); p.tri(a[2], b[2], b[3]); p.tri(a[2], b[3], a[3])

## a flat bar lying on a face: worn corners, dirt along its foot
static func _slab(p: Piece, c: Vector3, u: Vector3, w: Vector3, o: Vector3, s: Vector3) -> void:
	var e := Vector2(0.6, 0); var f := Vector2(0, 0.8); var a := u * s.x * 0.5; var b := w * s.y * 0.5; var t := o * s.z
	p.quad(c - a - b + t, c + a - b + t, c + a + b + t, c - a + b + t, o, e, e, e, e)
	for k: Array in [[a, b], [-a, b], [b, a], [-b, a]]:
		p.quad(c + k[0] - k[1] + t, c + k[0] + k[1] + t, c + k[0] + k[1], c + k[0] - k[1], k[0], e, e, f, f)

static func _block(p: Piece) -> void:
	_side(p, Vector3.UP, Vector3.RIGHT, Vector3.FORWARD, 2)
	_side(p, Vector3.DOWN, Vector3.RIGHT, Vector3.BACK, 1)
	_side(p, Vector3.BACK, Vector3.RIGHT, Vector3.UP, 0)
	_side(p, Vector3.FORWARD, Vector3.LEFT, Vector3.UP, 1)
	_side(p, Vector3.RIGHT, Vector3.FORWARD, Vector3.UP, 2)
	_side(p, Vector3.LEFT, Vector3.BACK, Vector3.UP, 0)
	# chamfers along the twelve edges and the eight corners between them
	const H := 0.5; const C := 0.47; var e := Vector2(1.0, 0)
	for ax in 3:
		for s1: float in [-1.0, 1.0]: for s2: float in [-1.0, 1.0]:
			var al := Vector3.ZERO; al[ax] = C
			var n1 := Vector3.ZERO; n1[(ax + 1) % 3] = s1
			var n2 := Vector3.ZERO; n2[(ax + 2) % 3] = s2
			p.quad(n1 * H + n2 * C - al, n1 * H + n2 * C + al, n1 * C + n2 * H + al, n1 * C + n2 * H - al, n1 + n2, e, e, e, e)
	for sx: float in [-1.0, 1.0]: for sy: float in [-1.0, 1.0]: for sz: float in [-1.0, 1.0]:
		var nr := Vector3(sx, sy, sz); var i := p.vert(Vector3(H * sx, C * sy, C * sz), nr, e)
		p.vert(Vector3(C * sx, H * sy, C * sz), nr, e); p.vert(Vector3(C * sx, C * sy, H * sz), nr, e); p.tri(i, i + 1, i + 2)
	# knocked about: two corners pushed in, the whole box a little out of square
	p.bend = func(q: Vector3) -> Vector3:
		var k := maxf(0.0, 1.0 - q.distance_to(Vector3(0.5, 0.5, 0.5)) / 0.6); q -= Vector3(0.13, 0.15, 0.1) * k * k
		k = maxf(0.0, 1.0 - q.distance_to(Vector3(-0.5, 0.45, -0.5)) / 0.7); q -= Vector3(-0.08, 0.1, -0.12) * k * k
		return q + Vector3(0.02 * q.y, 0.0, -0.03 * q.y)
