extends RefCounted
## mat500: three existing pieces that read as smooth clay or flat cards up close, reshaped where they are built.
## PC tier only (phones build exactly what they did); `--no-mat500` turns it off. Same places, same sizes, same
## materials' colours, same colliders (none of these meshes carry one): nothing is added or moved.
##  - Market Terrace rock: boulders were smooth-shaded low-poly balls with a 256 px noise over 6 m. Now faceted
##    (one normal a face, each face split in four and chipped inwards only) with sharper, layered stone noise.
##  - Hanging vines and flower-basket trails: plain green rectangles. Now a thin stem with pointed leaves, in the
##    same unit card space, so the breeze shader and every existing scale and colour still fit.
##  - Leaf and blossom balls (terrace trees, bushes, baskets, pots): bare 12-sided spheres with a hard shiny crescent.
##    The same ball, a little smaller, under a coat of small leaves that ends where the ball ended. `--no-mat500-puff`
##    turns off just this part.
##  - Reactive grass tufts: five flat-lime cones up to 1.6 m. Now 16 thin curved blades, lower, darker at the root.
const Device := preload("res://scripts/device.gd")
const O732 := preload("res://scripts/level/o732/o732.gd")      # fewer strand shapes
const L603 := preload("res://scripts/level/leaf603/leaf603.gd")

static var ON := not OS.get_cmdline_user_args().has("--no-mat500")
static var LOG := OS.get_cmdline_user_args().has("--mat500-log")     # prints each leaf ball as it is swapped in
static var _made := {}

static func on() -> bool:
	return ON and Device.tier() == "pc" and not Device.lite()

static func _h(a: float, b: float) -> float:
	return fposmod(sin(a * 127.1 + b * 311.7) * 43758.5453, 1.0)

static func _h3(p: Vector3) -> float:
	return fposmod(sin(p.dot(Vector3(12.9898, 78.233, 37.719))) * 43758.5453, 1.0)

# ------------------------------------------------------------------ rock
## the same chunk, each face split in four and pushed in a little (never out), one normal a face
static func chip(verts: PackedVector3Array, idx: PackedInt32Array) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for i in range(0, idx.size(), 3):
		var a := _dent(verts[idx[i]]); var b := _dent(verts[idx[i + 1]]); var c := _dent(verts[idx[i + 2]])
		if (b - a).cross(c - a).length_squared() < 1e-10: continue
		var ab := _dent((verts[idx[i]] + verts[idx[i + 1]]) * 0.5)
		var bc := _dent((verts[idx[i + 1]] + verts[idx[i + 2]]) * 0.5)
		var ca := _dent((verts[idx[i + 2]] + verts[idx[i]]) * 0.5)
		for v in [a, ab, ca, ab, b, bc, ca, bc, c, ab, bc, ca]: st.add_vertex(v)
	st.generate_normals()
	return st.commit()

## the dent depends only on the place, so faces that share a corner stay joined
static func _dent(p: Vector3) -> Vector3:
	return p * (1.0 - 0.05 * _h3((p * 50.0).round()))

## sharper stone over the same world mapping: the layers run level because the height axis tiles faster
static func rock_mat(m: StandardMaterial3D, hi: Color, lo: Color) -> void:
	var n := FastNoiseLite.new(); n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH; n.frequency = 0.006; n.fractal_octaves = 6
	n.fractal_gain = 0.62
	var g := Gradient.new(); g.set_color(0, lo); g.set_color(1, hi)
	g.add_point(0.4, hi.lerp(lo, 0.72)); g.add_point(0.5, hi.lerp(lo, 0.38)); g.add_point(0.62, hi.lerp(lo, 0.12))
	var alb := NoiseTexture2D.new(); alb.width = 512; alb.height = 512; alb.seamless = true; alb.noise = n; alb.color_ramp = g
	alb.generate_mipmaps = true
	if not _made.has("nor"):
		var r := FastNoiseLite.new(); r.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH; r.fractal_type = FastNoiseLite.FRACTAL_RIDGED
		r.frequency = 0.007; r.fractal_octaves = 5; r.fractal_gain = 0.55
		var nor := NoiseTexture2D.new(); nor.width = 512; nor.height = 512; nor.seamless = true; nor.noise = r
		nor.as_normal_map = true; nor.bump_strength = 14.0; nor.generate_mipmaps = true
		_made.nor = nor
	m.albedo_texture = alb; m.normal_texture = _made.nor; m.normal_scale = 1.0
	m.uv1_scale *= Vector3(2.0, 2.6, 2.0)

# ------------------------------------------------------------------ hanging vines
## a strand in the cloth card's unit space (x -0.5..0.5, y 0..-1): a stem and leaves in pairs. `len_m` and `wid_m`
## are the metres it will be scaled to, so the leaves come out leaf-shaped at any length
static func strand(len_m: float, wid_m: float) -> Mesh:     # load614: kept on disk between launches
	if O732.on(): var q := O732.strand(len_m, wid_m); len_m = q.x; wid_m = q.y      # fewer shapes, fewer draws
	var key := "strand%d_%d" % [clampi(int(round(len_m / 0.13)), 4, 22), clampi(int(round(wid_m * 10.0)), 2, 7)]
	if not _made.has(key): _made[key] = preload("res://scripts/level/load614/load614_mesh.gd").mesh("m500 " + key, func() -> Mesh: return _strand614(len_m, wid_m))
	return _made[key]
static func _strand614(len_m: float, wid_m: float) -> Mesh:
	var pairs := clampi(int(round(len_m / 0.13)), 4, 22)
	var wq := clampi(int(round(wid_m * 10.0)), 2, 7)
	var key := "strand%d_%d" % [pairs, wq]
	if _made.has(key): return _made[key]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var L := pairs * 0.13; var W := wq * 0.1
	var strands := clampi(int(round(W / 0.17)), 1, 4)             # a wide card hangs as a few strands of uneven length
	for s0 in strands:
		var off := (float(s0) + 0.5) / strands - 0.5
		var cut := 1.0 if s0 == strands / 2 else 0.55 + 0.4 * _h(s0, pairs + 31.0)
		var sway := func(t: float) -> float: return off + sin(t * 7.0 + pairs + s0 * 2.3) * 0.045 / W * minf(t * 4.0, 1.0)
		# the stem, a narrow ribbon that thins to the tip
		var seg := pairs
		for i in seg:
			var t0 := float(i) / seg; var t1 := float(i + 1) / seg
			var x0: float = sway.call(t0); var x1: float = sway.call(t1)
			var w0 := 0.011 / W * (1.0 - t0 * 0.6); var w1 := 0.011 / W * (1.0 - t1 * 0.6)
			var q := [Vector3(x0 - w0, -t0 * cut, 0), Vector3(x0 + w0, -t0 * cut, 0), Vector3(x1 + w1, -t1 * cut, 0), Vector3(x1 - w1, -t1 * cut, 0)]
			for k in [0, 1, 2, 0, 2, 3]:
				st.set_color(Color(0.42, 0.4, 0.34)); st.set_normal(Vector3(0, 0, 1)); st.add_vertex(q[k])
		for i in pairs * 2:
			var side := -1.0 if i % 2 else 1.0
			var t := (float(i) * 0.5 + 0.2 + 0.3 * _h(i + s0 * 57.0, pairs)) / pairs
			if t > 1.0: continue
			var big := (0.72 + 0.4 * _h(i, 3.0 + s0)) * (1.0 - 0.45 * t)      # smaller towards the tip
			var ln := 0.12 * big; var hw := ln * 0.36
			var droop := 0.5 + 0.7 * _h(i, 9.0 + s0)
			var dir := Vector2(side * cos(droop), -sin(droop)); var acr := Vector2(-dir.y, dir.x)
			var out := (_h(i, 5.0 + s0) - 0.35) * 0.09                         # leaves stand off the card, so it is not flat
			var o := Vector2(float(sway.call(t)) * W, -t * L * cut)
			var pts := [o, o + dir * ln * 0.42 + acr * hw, o + dir * ln, o + dir * ln * 0.42 - acr * hw]
			var zs := [0.0, out * 0.5 - 0.012, out, out * 0.5 - 0.012]
			var mid := o + dir * ln * 0.42
			var shade := 0.72 + 0.42 * _h(i, 13.0 + s0)
			var c := Color(shade * 0.96, shade, shade * 0.86)
			var v3 := func(p: Vector2, z: float) -> Vector3: return Vector3(p.x / W, maxf(p.y / L, -1.0), z)
			var m3: Vector3 = v3.call(mid, out * 0.5 + 0.012)             # a raised midrib: the two halves catch light apart
			for k in 4:
				var a3: Vector3 = v3.call(pts[k], zs[k]); var b3: Vector3 = v3.call(pts[(k + 1) % 4], zs[(k + 1) % 4])
				var half := 1.0 if k < 2 else -1.0
				var nr := Vector3(acr.x * half * 0.45, acr.y * half * 0.45 + 0.25, 0.8).normalized()
				for vv in [m3, a3, b3]:
					st.set_color(c * (0.8 if k == 0 or k == 3 else 1.0)); st.set_normal(nr); st.add_vertex(vv)
	var m := st.commit()
	_made[key] = m
	return m

# ------------------------------------------------------------------ reactive grass tufts
const GREEN := [Color(0.33, 0.53, 0.2), Color(0.43, 0.58, 0.24), Color(0.25, 0.46, 0.24)]
static func tuft(v: int) -> ArrayMesh:
	var key := "tuft%d" % (v % 3)
	if _made.has(key): return _made[key]
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var base: Color = GREEN[v % 3]
	var blades := 16; var segs := 4
	for i in blades:
		var a := (i + 0.7 * _h(i, v)) / blades * TAU * 2.0
		var ring := 0.03 + 0.09 * _h(i, v + 4.0)
		var dir := Vector3(cos(a), 0, sin(a))
		var h := 0.34 + 0.34 * _h(i, v + 8.0)
		var bend := 0.10 + 0.24 * _h(i, v + 12.0)
		var w := 0.016 + 0.012 * _h(i, v + 16.0)
		var face := a + PI * 0.5 + (_h(i, v + 20.0) - 0.5) * 1.2
		var side := Vector3(cos(face), 0, sin(face))
		var tint := base * (0.85 + 0.35 * _h(i, v + 24.0))
		var rows := []
		for s in segs + 1:
			var t := float(s) / segs
			var c := dir * (ring + bend * t * t) + Vector3(0, h * (t - 0.18 * t * t * bend * 4.0), 0)
			var hw := w * (1.0 - pow(t, 1.8))
			var col := tint.lerp(tint.lerp(Color(0.62, 0.68, 0.32), 0.55), t * t) * lerpf(0.42, 1.0, minf(t * 1.6, 1.0))
			rows.append([c - side * hw, c + side * hw, Color(col.r, col.g, col.b)])
		for s in segs:
			var p: Array = rows[s]; var q: Array = rows[s + 1]
			var nr := (dir * 0.5 + Vector3.UP).normalized()
			for e in [[p[0], p[2]], [p[1], p[2]], [q[1], q[2]], [p[0], p[2]], [q[1], q[2]], [q[0], q[2]]]:
				st.set_color(e[1]); st.set_normal(nr); st.add_vertex(e[0])
	st.set_material(_blade())
	var m := st.commit()
	_made[key] = m
	return m

static func _blade() -> StandardMaterial3D:
	if _made.has("blade"): return _made.blade
	var m := StandardMaterial3D.new(); m.resource_name = "mat500_blade"
	m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true
	m.roughness = 0.8; m.metallic_specular = 0.3; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.backlight_enabled = true; m.backlight = Color(0.12, 0.2, 0.05)
	_made.blade = m
	return m

# ------------------------------------------------------------------ leaf and blossom balls
static var PUFF := not OS.get_cmdline_user_args().has("--no-mat500-puff")
const PUFF_MATS := ["leaf", "leaf_dark", "blossom", "moss"]
## unit ball (radius 0.5) as a core and overlapping leaves. Every leaf has both faces drawn with the ball's own normal,
## so none turns dark from behind. `big`: tree-sized balls get more, finer leaves
static func puff(big: bool) -> Mesh:
	var key := "puff%d" % int(big)
	if _made.has(key): return _made[key]
	if L603.ON: _made[key] = L603.puff(big); return _made[key]      # leaf603: leaves shaped like leaves, closer together
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 210 if big else 70
	var ln := 0.155 if big else 0.24
	var core := 0.43 if big else 0.4
	var seg := 14 if big else 8; var rings := 8 if big else 5
	var at := func(i: int, j: int) -> Vector3:
		var th := PI * j / rings; var ph := TAU * i / seg
		return Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
	for j in rings:
		for i in seg:
			var a: Vector3 = at.call(i, j); var b: Vector3 = at.call(i + 1, j); var c: Vector3 = at.call(i + 1, j + 1); var d: Vector3 = at.call(i, j + 1)
			for v in ([a, c, b, a, d, c] if j > 0 and j < rings - 1 else ([a, d, c] if j == 0 else [a, c, b])):
				st.set_color(Color(0.62, 0.62, 0.62) * (0.8 + 0.2 * v.y)); st.set_normal(v); st.add_vertex(v * core)
	for i in n:
		var y := 1.0 - 2.0 * (i + 0.5) / n; var rr := sqrt(1.0 - y * y); var ph := i * 2.39996 + _h(i, 1.0) * 0.5
		var o := Vector3(rr * cos(ph), y, rr * sin(ph))
		var t := o.cross(Vector3.UP if absf(y) < 0.95 else Vector3.RIGHT).normalized().rotated(o, _h(i, 2.0) * TAU)
		var b := o.cross(t)
		var l := ln * (0.8 + 0.4 * _h(i, 3.0)); var w := l * 0.34
		var lift := l * (0.25 + 0.4 * _h(i, 4.0))
		var root := o * (core - 0.01); var mid := root + t * l * 0.45 + o * (lift * 0.75 + 0.02); var tip := root + t * l + o * lift
		if tip.length() > 0.5: tip = tip.normalized() * 0.5
		var shade := (0.84 + 0.26 * _h(i, 5.0)) * (0.86 + 0.14 * o.y)
		var nr := (o + t * 0.25).normalized()
		for e in [[root, mid - b * w, mid + b * w], [mid - b * w, tip, mid + b * w]]:
			for back in 2:
				for k in 3:
					var v: Vector3 = e[k if back == 0 else 2 - k]
					var g := shade * (0.72 if v == root else 1.0)
					st.set_color(Color(g, g, g)); st.set_normal(nr); st.add_vertex(v)
	var m := st.commit()
	_made[key] = m
	return m

## the ball's own material, reading the shade painted on the leaves
static func leafy(m: Material, name_: String) -> Material:
	if _made.has(name_): return _made[name_]
	var c := m.duplicate() as StandardMaterial3D
	c.vertex_color_use_as_albedo = true; c.vertex_color_is_srgb = true; c.rim = 0.12
	c.resource_name = "mat500_" + name_
	_made[name_] = c
	return c

## [mesh, material] for a kit piece that is a leaf ball, else []
static func ball(mesh: Mesh, sphere: Mesh, m: Material, mats: Dictionary, size: float) -> Array:
	if mesh != sphere or not PUFF or not on(): return []
	for k in PUFF_MATS:
		if mats.get(k) == m:
			if LOG: print("[mat500] ball %s" % ("big" if size > 0.9 else "small"))
			return [puff(size > 0.9), leafy(m, k)]
	return []

## the reactive bush: the same three balls, leafy (mats: the two leaf materials it used, main and side)
static func shrub(v: int, main: Material, side: Material, xf: Array) -> ArrayMesh:
	var key := "shrub%d" % (v % 3)
	if _made.has(key): return _made[key]
	if L603.ON and L603.L611.ON:      # leaf611: with the balls' far versions
		var j := ArrayMesh.new(); var parts := []
		for i in xf.size(): parts.append([puff(i == 0), xf[i]])
		L603.L611.join(j, parts.slice(0, 2), leafy(main, "shrub_%d" % main.get_instance_id()))
		if parts.size() > 2: L603.L611.join(j, parts.slice(2), leafy(side, "shrub_%d" % side.get_instance_id()))
		_made[key] = j; return j
	var a := SurfaceTool.new(); var b := SurfaceTool.new()
	for i in xf.size(): (a if i < 2 else b).append_from(puff(i == 0), 0, xf[i])
	a.set_material(leafy(main, "shrub_%d" % main.get_instance_id()))
	b.set_material(leafy(side, "shrub_%d" % side.get_instance_id()))
	var m := a.commit(); b.commit(m)
	if L603.ON: m = L603.shrub_far(m, [[true, false], [false]])      # o612: from where a leaf is a few pixels
	_made[key] = m
	return m
