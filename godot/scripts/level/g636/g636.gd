extends RefCounted
## g636: the Roof Gardens' hedges, flower beds and lawn edges up close (PC only; `--no-g636` = as before).
##   hedges  were a bare box showing through a few big ivy leaves, with open ends. Now clipped: small folded leaves all over
##           the same box, rounded corners, closed ends, a shaded layer behind. The leaves stop where the collider does.
##   beds    the blooms hovered over bare soil. Each has a stem with two leaves, and low leaves cover the soil.
##   lawns   ended in a paper-thin ragged cut with tall grass sticking out over the deck. Now the turf has a thickness: it rolls
##           down to earth along a slightly wavy line with rounded corners, short grass along the lip.
## Same places, sizes, colours and colliders. garden_kit and gardens_look draw the same random numbers as before, so nothing
## else moves. Everything repeats a few small meshes, so building it takes milliseconds.
const G813 := preload("res://scripts/level/g813/g813.gd")
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g636") and Device.tier() == "pc" and not Device.lite()
static var LOG: bool = OS.get_cmdline_user_args().has("--g636-log")
static var _made := {}
const MID := 0.012
const FAR := 0.04

static func _h(a: float, b: float) -> float: return fposmod(sin(a * 127.1 + b * 311.7) * 43758.5453, 1.0)

static func mat() -> ShaderMaterial:
	if not _made.has("mat"):
		var m := ShaderMaterial.new(); m.shader = preload("res://scripts/level/i659/i659.gd").garden(load("res://shaders/g636_leaf.gdshader")); _made.mat = m
	return _made.mat

## Many small leaves in one mesh, with lighter versions for further off
class Leaves:
	static var WIDE: bool = preload("res://scripts/level/g1028/g1028.gd").on()
	var v := PackedVector3Array(); var n := PackedVector3Array(); var c := PackedColorArray(); var u := PackedVector2Array()
	var near := PackedInt32Array(); var mid := PackedInt32Array(); var far := PackedInt32Array()

	func _add(p: Vector3, nr: Vector3, col: Color, uv: Vector2) -> int:
		v.append(p); n.append(nr); c.append(col); u.append(uv)
		return v.size() - 1

	## a pointed oval from `p` along `t`, folded along its middle and bent back at the tip; `up` = the way its face looks,
	## `out` = the way the plant's surface looks (most of the light comes from there, so the plant shades as one shape)
	func leaf(p: Vector3, t: Vector3, up: Vector3, out: Vector3, l: float, w: float, col: Color, sway: float, rnd: float, far_too := false, only_far := false) -> void:
		var b := t.cross(up).normalized()
		var lit := (out * 0.6 + up * 0.4).normalized()
		var dark := col * 0.62; var tip := col * 1.1
		var a := _add(p, lit, dark, Vector2(0, rnd))
		var side := []
		for s: float in [-1.0, 1.0]:
			var nr := (lit - b * s * 0.35).normalized()
			side.append([_add(p + t * l * 0.32 + b * s * w + up * w * 0.38, nr, col * 0.94, Vector2(sway * 0.4, rnd)),
				_add(p + t * l * 0.7 + b * s * w * 0.72 + up * w * 0.22, nr, col, Vector2(sway * 0.8, rnd))])
		var e := _add(p + t * l - up * l * 0.14, lit, tip, Vector2(sway, rnd))
		var ml: int = side[0][0]; var mr: int = side[1][0]; var ul: int = side[0][1]; var ur: int = side[1][1]
		var two := [a, ml, e, a, e, mr] if WIDE else [a, ul, e, a, e, ur]      # g1028: over the widest corners, so a lighter leaf covers nearly what the full one does
		if only_far: far.append_array(two); return
		var mb := _add(p + t * l * 0.5 + up * l * 0.02, lit, col * 0.8, Vector2(sway * 0.5, rnd))      # the middle rib, darker
		near.append_array([a, ml, mb, ml, ul, mb, ul, e, mb, e, ur, mb, ur, mr, mb, mr, a, mb])
		mid.append_array(two)
		if far_too: far.append_array(two)

	func done() -> ArrayMesh:
		var arr := []; arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n; arr[Mesh.ARRAY_COLOR] = c; arr[Mesh.ARRAY_TEX_UV] = u; arr[Mesh.ARRAY_INDEX] = near
		var m := ArrayMesh.new()
		var lods := { MID: mid }
		if not far.is_empty(): lods[FAR * (2.0 if WIDE else 1.0)] = far      # g1028: the few big leaves from about 80 m, not 40
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], lods)
		return m

# ------------------------------------------------------------------ hedges
const HX := 0.4; const HY := 1.0; const R := 0.09      # the hedge the pieces are made for (half width, height, corner rounding)

## leaves over one flat face: `at` + a*s + b*t for s, t in 0..1, looking along `o`; the box is lo..hi with rounded corners
static func _face(L: Leaves, at: Vector3, a: Vector3, b: Vector3, o: Vector3, lo: Vector3, hi: Vector3, sd: int) -> void:
	for layer in 3:      # lit leaves, a shaded layer under them, and a few big ones that stand in from afar
		var per: float = [300.0, 130.0, 75.0][layer]
		var la := a.length(); var lb := b.length(); var na := maxi(1, roundi(la * sqrt(per))); var nb := maxi(1, roundi(lb * sqrt(per)))
		for i in na:
			for j in nb:
				var k := float(i * 131 + j * 7 + sd * 977 + layer * 3119)
				var p := at + a * ((i + _h(k, 1.0)) / na) + b * ((j + _h(k, 2.0)) / nb)
				var q := p.clamp(lo + Vector3.ONE * R, hi - Vector3.ONE * R); q.z = clampf(p.z, lo.z, hi.z - R)
				var out := (p - q).normalized() if p.distance_to(q) > 0.001 else o
				p = q + out * (R - 0.035 + (_h(k, 3.0) - 0.5) * 0.03 - (0.03 if layer == 1 else 0.0))
				p.y = maxf(p.y, 0.02)
				# up and outward, any way round, tilted off the surface
				var side := out.cross(Vector3.UP if absf(out.y) < 0.9 else Vector3.RIGHT).normalized()
				var t := side.rotated(out, _h(k, 4.0) * TAU); t = (t + (Vector3.UP - out * out.y) * 0.45).normalized()
				var lift := 0.2 + 0.45 * _h(k, 5.0)
				if layer == 0 and _h(k, 9.0) > 0.985: lift = 1.1      # a shoot the shears missed
				var dir := (t * cos(lift) + out * sin(lift)).normalized(); var up := (out - dir * out.dot(dir)).normalized()
				var g := (0.78 + 0.34 * _h(k, 6.0)) * (0.8 + 0.2 * clampf(p.y / HY, 0.0, 1.0) + 0.08 * out.y)
				if layer == 1: g *= 0.5
				var l: float = lerpf(0.075, 0.112, _h(k, 7.0)) * [1.0, 1.25, 1.9][layer]
				L.leaf(p, dir, up, out, l, l * (0.27 + 0.06 * _h(k, 8.0)), Color(g, g, g), 0.6 if layer == 0 else 0.0, _h(k, 10.0), false, layer == 2)

static func _run_mesh() -> ArrayMesh:      # one metre of hedge along z
	if not _made.has("run"):
		var L := Leaves.new(); var lo := Vector3(-HX, -0.1, -0.5); var hi := Vector3(HX, HY, 0.5 + R)
		_face(L, Vector3(HX, 0, -0.5), Vector3(0, 0, 1), Vector3(0, HY, 0), Vector3.RIGHT, lo, hi, 1)
		_face(L, Vector3(-HX, 0, -0.5), Vector3(0, 0, 1), Vector3(0, HY, 0), Vector3.LEFT, lo, hi, 2)
		_face(L, Vector3(-HX, HY, -0.5), Vector3(0, 0, 1), Vector3(HX * 2, 0, 0), Vector3.UP, lo, hi, 3)
		_made.run = L.done()
	return _made.run

static func _end_mesh() -> ArrayMesh:      # the last 0.12 m and the end face, looking along +z (face at z 0)
	if not _made.has("end"):
		var L := Leaves.new(); var lo := Vector3(-HX, -0.1, -0.12); var hi := Vector3(HX, HY, 0.0)
		_face(L, Vector3(-HX, 0, 0), Vector3(HX * 2, 0, 0), Vector3(0, HY, 0), Vector3.BACK, lo, hi, 4)
		_face(L, Vector3(HX, 0, -0.12), Vector3(0, 0, 0.12), Vector3(0, HY, 0), Vector3.RIGHT, lo, hi, 5)
		_face(L, Vector3(-HX, 0, -0.12), Vector3(0, 0, 0.12), Vector3(0, HY, 0), Vector3.LEFT, lo, hi, 6)
		_face(L, Vector3(-HX, HY, -0.12), Vector3(0, 0, 0.12), Vector3(HX * 2, 0, 0), Vector3.UP, lo, hi, 7)
		_made.end = L.done()
	return _made.end

## garden_kit.hedge()'s own leaf balls go in a batch of their own, so gardens_look can leave them out
static func key() -> String: return "leafhedge" if ON else "leaf"

## gardens_look: `core` is the hedge's box (0.92 of the width, 0.9 of the height). Gives back the dark box to draw inside.
static func hedge(root: Node3D, core: Transform3D, box: Color) -> Transform3D:
	var col := box * Color(0.76, 0.88, 0.68)      # thin leaves let light through: this lands on the old green
	var s := core.basis.get_scale(); var bx := core.basis.orthonormalized()
	var w := s.x / 0.92; var h := s.y / 0.9; var foot := core.origin - Vector3(0, s.y * 0.5, 0)
	var k := Vector3(w / (HX * 2), h / HY, 1.0)
	var len := s.z - 0.24; var n := maxi(1, roundi(len)); var step := len / n
	var run := _mm(_run_mesh(), n); var end := _mm(_end_mesh(), 2)
	for i in n:
		var turn := Basis(Vector3.UP, PI) if i % 2 == 1 else Basis.IDENTITY      # the same metre, the other way round
		run.set_instance_transform(i, Transform3D(bx * turn * Basis.from_scale(Vector3(k.x, k.y, step)), foot + bx * Vector3(0, 0, -len / 2 + (i + 0.5) * step)))
		var g := 0.95 + 0.1 * _h(i, foot.x)
		run.set_instance_color(i, Color(col.r * g, col.g * g, col.b * g))
	for i in 2:
		var turn := Basis(Vector3.UP, PI * i)
		end.set_instance_transform(i, Transform3D(bx * turn * Basis.from_scale(k), foot + bx * turn * Vector3(0, 0, s.z / 2)))
		end.set_instance_color(i, col)
	for mm in [run, end]: _put(root, mm, "G636_leaf_hedge")
	return Transform3D(bx * Basis.from_scale(s * Vector3(0.86, 0.94, 1.0) - Vector3(0, 0, 0.16)), foot + Vector3(0, s.y * 0.49, 0))

## the boxes inside the hedges: garden_kit's leaf material sways a whole box to and fro, out through the leaves
static func inside() -> Material:
	if not _made.has("inside"):
		var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.roughness = 1.0; m.metallic_specular = 0.1; _made.inside = m
	return _made.inside

static func _mm(mesh: Mesh, n: int) -> MultiMesh:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.mesh = mesh; mm.instance_count = n
	return mm

static func _put(root: Node3D, mm: MultiMesh, name: String) -> MultiMeshInstance3D:
	var mi := MultiMeshInstance3D.new(); mi.name = name; mi.multimesh = mm; mi.material_override = preload("res://scripts/level/i659/i659.gd").stiff(mat()) if name == "G636_leaf_hedge" else mat()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi

# ------------------------------------------------------------------ flower beds
## a stem from the soil to the bloom at `p` (garden_kit batches it)
static func stem(K, p: Vector3, soil: float) -> void:
	if not ON or p.y - soil < 0.08: return
	if not _made.has("stem"):
		var L := Leaves.new(); var g := Color(0.8, 0.8, 0.8); var prev := []
		for i in 4:      # a slightly bowed three-sided stalk
			var y := i / 3.0; var o := Vector3(0.05 * sin(PI * y), y, 0.0); var ring := []
			for j in 3:
				var a := TAU * j / 3.0; var d := Vector3(cos(a), 0, sin(a))
				ring.append(L._add(o + d * lerpf(0.011, 0.007, y), d, g * lerpf(0.6, 1.0, y), Vector2(0, 0.3)))
			for j in (3 if i > 0 else 0):
				var m := (j + 1) % 3; var q := [prev[j], prev[m], ring[m], prev[j], ring[m], ring[j]]
				L.near.append_array(q); L.mid.append_array(q)
			prev = ring
		for i in 2:
			var a := 0.6 + i * 2.6; var d := Vector3(cos(a), 0.0, sin(a)); var t := (d + Vector3.UP * 0.7).normalized()
			L.leaf(Vector3(0.04, 0.32 + i * 0.2, 0), t, (Vector3.UP - t * t.y).normalized(), (d * 0.3 + Vector3.UP).normalized(), 0.13, 0.026, g, 0.4, 0.2 + i * 0.5)
		_made.stem = L.done()
	K.add_inst("g636_stem", _made.stem, mat(), Transform3D(Basis(Vector3.UP, _h(p.x, p.z) * TAU).scaled_local(Vector3(1, p.y - soil, 1)), Vector3(p.x, soil, p.z)), Color(0.3, 0.56, 0.24), false)

## low leaves over the soil of a bed (its inside is w by d, the soil's top at `at`)
static func cover(K, at: Vector3, w: float, d: float) -> void:
	if not ON: return
	if not _made.has("cover"):
		var L := Leaves.new()
		for i in 13:
			var a := i * 2.4 + _h(i, 1.0) * 0.6; var o := Vector3(cos(a), 0, sin(a)); var r := 0.02 + 0.09 * sqrt(i / 13.0)
			var lift := lerpf(1.0, 0.25, i / 13.0); var t := (o * cos(lift) + Vector3.UP * sin(lift)).normalized()
			var g := 0.72 + 0.4 * _h(i, 2.0)
			L.leaf(o * r + Vector3(0, 0.012, 0), t, (Vector3.UP - t * t.y).normalized(), (Vector3.UP + o * 0.4).normalized(), 0.1 + 0.05 * _h(i, 3.0), 0.034, Color(g, g, g), 0.5, _h(i, 4.0), i % 2 == 0)
		_made.cover = L.done()
	var nx := maxi(1, roundi(w / 0.21)); var nz := maxi(1, roundi(d / 0.21))
	for i in nx:
		for j in nz:
			var k := at.x * 3.1 + at.z * 7.7 + i * 13.0 + j * 57.0
			var p := at + Vector3((i + 0.5 + (_h(k, 1.0) - 0.5) * 0.7) / nx * w - w / 2, 0, (j + 0.5 + (_h(k, 2.0) - 0.5) * 0.7) / nz * d - d / 2)
			var s := lerpf(0.8, 1.25, _h(k, 3.0)); var g := 0.9 + 0.2 * _h(k, 5.0)
			K.add_inst("g636_cover", _made.cover, mat(), Transform3D(Basis(Vector3.UP, _h(k, 4.0) * TAU).scaled(Vector3(s, s, s)), p), Color(0.17 * g, 0.42 * g, 0.13), false)

# ------------------------------------------------------------------ lawns
const CUT := 0.36
## the outer foot of the turf: [point, outward direction] about every 0.25 m round a lawn of w by d, wavy, corners rounded
static func _outline(w: float, d: float, sd: float) -> Array:
	var r := 0.45; var raw := []; var hx := w / 2 - 0.13; var hz := d / 2 - 0.13
	for c in 4:
		var m := Vector2([1, -1, -1, 1][c] * (hx - r), [1, 1, -1, -1][c] * (hz - r)); var a0 := c * PI / 2
		for i in 5: raw.append([m + Vector2.from_angle(a0 + i * PI / 8) * r, Vector2.from_angle(a0 + i * PI / 8)])
		var nm := Vector2([-1, -1, 1, 1][c] * (hx - r), [1, -1, -1, 1][c] * (hz - r)); var a1 := Vector2.from_angle(a0 + PI / 2)
		var p0 := m + a1 * r; var p1 := nm + a1 * r; var n := maxi(1, roundi(p0.distance_to(p1) / 0.25))
		for i in range(1, n): raw.append([p0.lerp(p1, float(i) / n), a1])
	for i in raw.size():
		var p: Vector2 = raw[i][0]
		raw[i][0] = p + raw[i][1] * (0.035 * sin(p.x * 2.1 + p.y * 1.7 + sd) + 0.022 * sin(p.x * 5.3 - p.y * 4.7 + sd * 2.0))
	return raw

## gardens_look, once the lawn has its good surface
static func lawns(K, root: Node3D) -> void:
	if not ON: return
	var t0 := Time.get_ticks_usec()
	var m: ShaderMaterial = K.lawn_mat; m.shader = load("res://shaders/g636_lawn.gdshader"); m.set_shader_parameter("cut", CUT)
	var rim: ShaderMaterial = m.duplicate(); rim.set_shader_parameter("cut", 0.0)
	# from the lawn out to the deck: [metres in from the foot, height over the lawn, green]. The lawn lies 25 mm over the deck.
	const PROF := [[0.3, 0.002, 1.0], [0.16, 0.016, 1.0], [0.07, 0.02, 1.0], [0.025, 0.012, 0.8], [0.006, -0.004, 0.25], [0.0, -0.027, 0.0]]
	var prof: Array = G813.PROF if G813.ON else PROF      # g813: a softer foot
	var count := 0
	for c in root.get_children():
		if not (c is MeshInstance3D and (c as MeshInstance3D).material_override == K.lawn_mat and (c as MeshInstance3D).mesh is PlaneMesh): continue
		var at: Vector3 = (c as MeshInstance3D).position; var sz: Vector2 = ((c as MeshInstance3D).mesh as PlaneMesh).size
		var line := _outline(sz.x, sz.y, at.x)
		var v := PackedVector3Array(); var n := PackedVector3Array(); var cl := PackedColorArray(); var ix := PackedInt32Array(); var w := prof.size()
		for i in line.size() + 1:
			var e: Array = line[i % line.size()]; var o: Vector2 = e[1]
			for j in w:
				var q: Vector2 = e[0] - o * float(prof[j][0]); v.append(Vector3(q.x, prof[j][1], q.y))
				var a: Array = prof[maxi(j - 1, 0)]; var b: Array = prof[mini(j + 1, w - 1)]
				var sl := Vector2(float(a[1]) - float(b[1]), float(a[0]) - float(b[0])).normalized()
				n.append(Vector3(o.x * sl.x, sl.y, o.y * sl.x).normalized()); cl.append(Color(prof[j][2], 0, 0))
				if i > 0 and j > 0:
					var k := i * w + j; ix.append_array([k, k - 1, k - w - 1, k, k - w - 1, k - w])
		var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n; arr[Mesh.ARRAY_COLOR] = cl; arr[Mesh.ARRAY_INDEX] = ix
		var am := ArrayMesh.new(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var mi := MeshInstance3D.new(); mi.name = "G636_turf"; mi.mesh = am; mi.material_override = rim; mi.position = at
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; root.add_child(mi)
		# short grass along the lip, a quarter metre at a time
		var mm := _mm(_lip_mesh(), line.size())
		for i in line.size():
			var p: Vector2 = line[i][0]; var q: Vector2 = line[(i + 1) % line.size()][0]; var t := (q - p); var o := Vector2(t.y, -t.x).normalized()
			mm.set_instance_transform(i, Transform3D(Basis(Vector3(t.x, 0, t.y) * (-1.0 if i % 2 == 1 else 1.0), Vector3.UP * (0.85 + 0.35 * _h(i, at.x)), Vector3(o.x, 0, o.y)), at + Vector3((p.x + q.x) / 2, 0, (p.y + q.y) / 2)))
			var g := 0.88 + 0.24 * _h(i, at.z); mm.set_instance_color(i, Color(g, g, g))
		_put(root, mm, "G636_lawn_lip").visibility_range_end = 45.0
		count += 1
	if LOG: print("[g636] %d lawns edged in %.1f ms" % [count, (Time.get_ticks_usec() - t0) / 1000.0])

## blades along x -0.5..0.5 (stretched to the piece's length), +z looks out over the deck
static func _lip_mesh() -> ArrayMesh:
	if _made.has("lip"): return _made.lip
	var L := Leaves.new(); const ROOT := Color(0.07, 0.16, 0.05); const TIP := Color(0.27, 0.43, 0.12); const DRY := Color(0.46, 0.43, 0.17)
	for i in 34:
		var k := float(i); var z := -0.015 - 0.2 * _h(k, 1.0) * _h(k, 2.0); var x := (i + 0.5) / 34.0 - 0.5
		var p := Vector3(x, 0.014 if z < -0.03 else 0.004, z); var a := _h(k, 3.0) * TAU; var hgt := lerpf(0.05, 0.13, _h(k, 4.0))
		var lean := Vector3((_h(k, 5.0) - 0.5) * 0.25, 0, 0.02 + 0.05 * _h(k, 6.0)); var s := Vector3(cos(a) * 4.0, 0, sin(a)) * 0.006      # x is squeezed to a quarter
		var tip := TIP.lerp(DRY, 0.7 if _h(k, 7.0) > 0.82 else 0.0); var nr := Vector3(0, 1, 0.35).normalized(); var r := _h(k, 8.0)
		var b0 := L._add(p - s, nr, ROOT, Vector2(0, r)); var b1 := L._add(p + s, nr, ROOT, Vector2(0, r))
		var m := p + lean * 0.35 + Vector3(0, hgt * 0.6, 0); var mc := ROOT.lerp(tip, 0.6)
		var m0 := L._add(m - s * 0.75, nr, mc, Vector2(0.3, r)); var m1 := L._add(m + s * 0.75, nr, mc, Vector2(0.3, r))
		var e := L._add(p + lean + Vector3(0, hgt, 0), nr, tip, Vector2(0.8, r))
		L.near.append_array([b0, b1, m1, b0, m1, m0, m0, m1, e]); L.mid.append_array([b0, b1, e])
		if i % 2 == 0: L.far.append_array([b0, b1, e])
	_made.lip = L.done()
	return _made.lip

## the grass seeder: tufts that would stick out past the turf stand a little further in
static func pull(p: Vector3, c: Vector3, sz: Vector2) -> Vector3:
	var m := 0.36 + 0.3 * _h(p.x, p.z)
	return Vector3(clampf(p.x, c.x - sz.x / 2 + m, c.x + sz.x / 2 - m), p.y, clampf(p.z, c.z - sz.y / 2 + m, c.z + sz.y / 2 - m))
