extends RefCounted
## heap691 (PC only, `--no-heap691` = off): the Market Terrace's woodwork and rugs held up close. terrace/tkit.gd made its
## goods heaps, stalls and tea tables from plain boxes with one plank picture over them, and its rugs from three slabs four
## millimetres apart. Now the crates are slatted, with corner boards and nails, the stalls have a framed counter with painted
## panels, a boarded back and a stitched awning, the tables and stools are turned, and the rugs are woven, with fringes.
## Same places, sizes, colours and colliders; what stands on the counters and shelves is goods503's and stays.
const Device := preload("res://scripts/device.gd")
const L511 := preload("res://scripts/level/lod511/lod511.gd")
const Look501 := preload("res://scripts/level/look501/look501.gd")
const P532 := preload("res://scripts/level/plot532/plot532.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-heap691") and Device.tier() == "pc"
static var _made := {}

## lod511's simplifier can't thin out what is made of many loose pieces, so these bring their own lighter versions
class Step:
	static func mesh(a: Array, lods: Dictionary) -> ArrayMesh:
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], lods if L511.on() else {})
		return m

# ------------------------------------------------------------------ boards
## boards sawn from long planks: UV runs in metres along and across each board, COLOR is its shade (rgb) and whether this is
## the sawn end (a = 0)
class Boards:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var t := PackedFloat32Array()
	var uv := PackedVector2Array(); var c := PackedColorArray(); var ix := PackedInt32Array()
	var flat := PackedInt32Array()       # the lighter version some way off: the faces without the bevels
	var skin := PackedInt32Array()       # and far away: only the face of each board that looks out from `mid`
	var mid := Vector3.ZERO
	var rng := RandomNumberGenerator.new()

	func _init(seed_: int) -> void: rng.seed = seed_

	func _poly(ps: Array, nm: Vector3, along: Vector3, o: Vector2, x0: Transform3D, col: Color, far := 0) -> void:
		var b := v.size(); var side := nm.cross(along)
		if side.length() < 0.5: side = Vector3.UP if absf(along.y) < 0.5 else Vector3.RIGHT
		var tg := side.cross(nm).normalized()
		for p: Vector3 in ps:
			v.append(x0 * p); n.append((x0.basis * nm).normalized()); c.append(col)
			uv.append(Vector2(p.dot(along), p.dot(side.normalized())) + o)
			var g := (x0.basis * tg).normalized(); t.append_array([g.x, g.y, g.z, 1.0])
		var flip: bool = (ps[1] - ps[0]).cross(ps[2] - ps[0]).dot(nm) > 0.0      # front faces run clockwise
		var q := PackedInt32Array()
		for i in range(1, ps.size() - 1): q.append_array([b, b + i + 1, b + i] if flip else [b, b + i, b + i + 1])
		ix.append_array(q)
		if far > 0: flat.append_array(q)
		if far > 1: skin.append_array(q)

	## one board, `size` along its own axes and standing at x0, with a worn, bevelled edge r; the grain runs along its longest side
	func board(x0: Transform3D, size: Vector3, shade := 1.0, r := 0.004, wobble := true) -> void:
		var h := size * 0.5; r = minf(r, h[h.min_axis_index()] * 0.7)
		var ax := size.max_axis_index(); var along := Vector3.ZERO; along[ax] = 1.0
		var o := Vector2(rng.randf() * 40.0, rng.randf() * 40.0)
		var s := shade * (rng.randf_range(0.84, 1.1) if wobble else 1.0); var warm := rng.randf_range(-0.03, 0.03) if wobble else 0.0
		var col := Color(s * (1.0 + warm), s, s * (1.0 - warm), 1.0); var worn := Color(col.r * 1.28, col.g * 1.25, col.b * 1.2, 1.0)
		var thin := size.min_axis_index(); var out := (x0.origin - mid) * x0.basis; var body := shade < 0.5
		for a in 3:
			var u := (a + 1) % 3; var w := (a + 2) % 3
			for sg in [-1.0, 1.0]:
				var nm := Vector3.ZERO; nm[a] = sg
				var ps := []
				for q in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
					var p := Vector3.ZERO; p[a] = sg * h[a]; p[u] = q[0] * (h[u] - r); p[w] = q[1] * (h[w] - r); ps.append(p)
				_poly(ps, nm, along, o, x0, col if a != ax else Color(col.r, col.g, col.b, 0.0), 2 if body or (a == thin and sg * out[a] > 0.0) else 1)
				for s2 in [-1.0, 1.0]:      # the bevel between this face and the next axis' face
					var nb := Vector3.ZERO; nb[a] = sg; nb[u] = s2
					var e := []
					for q in [[0, -1], [0, 1], [1, 1], [1, -1]]:
						var p := Vector3.ZERO; p[w] = q[1] * (h[w] - r)
						p[a] = sg * (h[a] if q[0] == 0 else h[a] - r); p[u] = s2 * (h[u] - r if q[0] == 0 else h[u]); e.append(p)
					_poly(e, nb.normalized(), along, o, x0, worn)
		for i in 8:
			var d := Vector3(-1 if i & 1 else 1, -1 if i & 2 else 1, -1 if i & 4 else 1)
			var e := []
			for a in 3: var p := d * (h - Vector3.ONE * r); p[a] = d[a] * h[a]; e.append(p)
			_poly(e, d.normalized(), along, o, x0, worn)

	func mesh() -> ArrayMesh:
		var a := []; a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_TANGENT] = t; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_INDEX] = ix
		return Step.mesh(a, {0.01: flat, 0.045: skin})

static func _at(p: Vector3, rot := Vector3.ZERO) -> Transform3D: return Transform3D(Basis.from_euler(rot), p)

const WOOD := """
shader_type spatial;
uniform vec4 col : source_color;
uniform float gloss = 0.68;
uniform float show = 1.0;      // how strongly the grain shows (painted boards: little)
float h1(vec2 p) { p = fract(p * vec2(0.1031, 0.1030)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x); }
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h1(i), h1(i + vec2(1, 0)), f.x), mix(h1(i + vec2(0, 1)), h1(i + vec2(1, 1)), f.x), f.y); }
// growth rings cut lengthways, bent round the odd knot; x along the board, y across, in metres. fine = 0 far away
float grain(vec2 m, float fine, float mid) {
	float bend = vn(m * vec2(1.7, 6.0)) * 0.05 + vn(m * vec2(0.5, 14.0) + 7.0) * 0.035;
	float rings = 0.5 + 0.5 * sin((m.y + bend) * 190.0);
	float some = vn(m * vec2(0.8, 24.0) + 19.0);      // some rings dark, some hardly there
	return mix(0.5, 0.25 + rings * rings * some * 0.9, mid) + (vn(m * vec2(7.0, 520.0)) - 0.5) * 0.5 * fine;
}
void fragment() {
	vec2 m = UV;
	float px = max(length(vec2(dFdx(m.y), dFdy(m.y))), 1e-5);
	float fine = clamp(0.0016 / px - 0.6, 0.0, 1.0), mid = clamp(0.010 / px - 0.8, 0.0, 1.0);
	vec3 c = col.rgb * COLOR.rgb;
	if (COLOR.a < 0.5) {      // the sawn end: darker, with rings
		float d = length(m - floor(m / 0.4) * 0.4 - vec2(0.2, -0.1));
		c *= 0.62 + 0.12 * mid * sin(d * 420.0) * show;
	} else {
		float g = grain(m, fine, mid);
		float e = 0.0005 + px;
		float gy = grain(m + vec2(0.0, e), fine, mid);
		c *= mix(1.0, 1.16 - 0.42 * g, show);
		c *= 0.93 + 0.14 * vn(m * vec2(1.3, 9.0) + 3.0);      // lighter and darker lengths
		NORMAL_MAP = vec3(0.5, 0.5 + clamp((g - gy) * 0.00022 / e, -0.2, 0.2) * mid * show, 1.0);
		NORMAL_MAP_DEPTH = 1.0;
	}
	ALBEDO = c;
	ROUGHNESS = gloss;
	SPECULAR = 0.35;
}
"""

## a board material in a kit colour ("wood", "wood_dark", or paint)
static func wood(k: String) -> Material:
	if _made.has(k + "_m"): return _made[k + "_m"]
	if not _made.has("sh"): var sh := Shader.new(); sh.code = WOOD; _made.sh = sh
	var m := ShaderMaterial.new(); m.shader = _made.sh
	var pic := Color(0.557, 0.386, 0.228).srgb_to_linear()      # the old plank picture's own mean colour
	match k:
		"wood": m.set_shader_parameter("col", (pic * Color(1.0, 0.95, 0.9).srgb_to_linear()).linear_to_srgb())
		"wood_dark": m.set_shader_parameter("col", (pic * Color(0.6, 0.48, 0.4).srgb_to_linear()).linear_to_srgb())
		"terracotta": m.set_shader_parameter("col", Color(0.82, 0.42, 0.28)); m.set_shader_parameter("show", 0.25); m.set_shader_parameter("gloss", 0.5)
	_made[k + "_m"] = m
	return m

static func _once(k: String, f: Callable) -> Mesh:
	if not _made.has(k): _made[k] = f.call()
	return _made[k]

## its big shapes are grouped by 16 m squares, so that each square goes over to its lighter version by itself (part of the
## kit's batch key, see leaf611)
static var _own := {}
static func square(mesh: Mesh, at: Vector3) -> String:
	return "_%d_%d" % [floori(at.x / 16.0), floori(at.z / 16.0)] if _own.has(mesh.get_instance_id()) else ""

static func _keep(l: Array) -> Array:
	for e in l: _own[e[0].get_instance_id()] = true
	return l

# ------------------------------------------------------------------ crates
## a slatted crate `s` across, standing on y 0 at x0: slats round a dark inside, corner boards, a lid
static func _crate(b: Boards, nails: Nails, x0: Transform3D, s: Vector3, brace := false) -> void:
	const T := 0.024
	var hy := s.y * 0.5; var up := x0 * _at(Vector3(0, hy, 0)); b.mid = up.origin
	b.board(up, s - Vector3.ONE * T * 3.2, 0.16, 0.002, false)      # what you see between the slats
	var rows := maxi(3, roundi((s.y - 0.03) / 0.17)); var rh := (s.y - 0.05) / rows
	for side in 4:
		var wd := s.x if side % 2 == 0 else s.z; var dp := s.z if side % 2 == 0 else s.x
		var F := up * _at(Vector3.ZERO, Vector3(0, side * PI / 2, 0))
		var full := wd - (0.0 if side % 2 == 0 else T * 2.0)
		for i in rows:
			b.board(F * _at(Vector3(b.rng.randf_range(-0.003, 0.003), -hy + 0.012 + rh * (i + 0.5), dp * 0.5 - T * 1.5), Vector3(0, 0, b.rng.randf_range(-0.007, 0.007))), Vector3(wd - T * 2.2, rh - 0.012, T), 1.0)
		for e in [-1.0, 1.0]:
			b.board(F * _at(Vector3(e * (full * 0.5 - 0.036), 0, dp * 0.5 - T * 0.5)), Vector3(0.072, s.y - 0.028, T), 0.94)
			for i in rows: nails.nail(F * _at(Vector3(e * (full * 0.5 - 0.036) + (0.014 if i % 2 else -0.014), -hy + 0.012 + rh * (i + 0.5), dp * 0.5)))
		if brace and side % 2 == 0:      # a slanting board, between the corner boards
			var iw := wd - 0.15; var ih := s.y - 0.1; var a := atan2(ih - 0.06, iw - 0.02)
			b.board(F * _at(Vector3(0, 0, dp * 0.5 - T * 0.45), Vector3(0, 0, a)), Vector3(Vector2(iw - 0.05, ih - 0.09).length(), 0.066, T * 0.9), 0.9)
	var n := maxi(3, roundi(s.z / 0.15)); var lw := s.z / n      # the lid; its boards run across, over the corner boards
	for i in n: b.board(up * _at(Vector3(0, hy - 0.011, -s.z * 0.5 + lw * (i + 0.5)), Vector3(0, b.rng.randf_range(-0.004, 0.004), 0)), Vector3(s.x + 0.008, 0.022, lw - 0.007), 1.05)

## domed nail heads, six triangles each, facing +z of the place they are driven in at
class Nails extends P532.Kit532:
	func nail(x: Transform3D, r := 0.0085) -> void:
		if not p.has("n"): p["n"] = PackedVector3Array(); n["n"] = PackedVector3Array(); ix["n"] = PackedInt32Array()
		var b: int = p["n"].size(); p["n"].append(x * Vector3(0, 0, 0.004)); n["n"].append(x.basis.z.normalized())
		for i in 6:
			var d := Vector3(cos(TAU * i / 6), sin(TAU * i / 6), 0)
			p["n"].append(x * (d * r)); n["n"].append((x.basis * (d + Vector3(0, 0, 0.6))).normalized())
			ix["n"].append_array([b, b + 1 + (i + 1) % 6, b + 1 + i])

	func mesh() -> ArrayMesh:
		var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = p["n"]; a[Mesh.ARRAY_NORMAL] = n["n"]; a[Mesh.ARRAY_INDEX] = ix["n"]
		var one := PackedInt32Array()
		for b in range(0, p["n"].size(), 7): one.append_array([b + 1, b + 5, b + 3])
		return Step.mesh(a, {0.01: one, 0.03: one.slice(0, 3)})


## goods_heap()'s three crates. false: not ours
static func heap(TK, T: Transform3D, s: float) -> bool:
	if not ON: return false
	if not _made.has("heap"):
		var a := Boards.new(6911); var d := Boards.new(6912); var k := Nails.new()
		_crate(a, k, _at(Vector3.ZERO), Vector3(0.8, 0.7, 0.8), true)
		_crate(d, k, _at(Vector3(0.75, 0, 0.1), Vector3(0, 0.3, 0)), Vector3(0.6, 0.6, 0.7))
		_crate(a, k, _at(Vector3(0.1, 0.7, 0.05), Vector3(0, 0.5, 0)), Vector3(0.55, 0.5, 0.55))
		_made.heap = _keep([[a.mesh(), wood("wood")], [d.mesh(), wood("wood_dark")], [k.mesh(), TK.mat("iron")]])
	var x := T * Transform3D(Basis().scaled(Vector3.ONE * s), Vector3.ZERO)
	for e in _made.heap: TK.add(e[0], e[1], x, e[1] != TK.mat("iron"))
	return true

# ------------------------------------------------------------------ stalls
## stall()'s counter, back and shelves
static func stand(TK, T: Transform3D) -> bool:
	if not ON: return false
	if not _made.has("stand"):
		var d := Boards.new(6913); var a := Boards.new(6914); var r := Boards.new(6915); var k := Nails.new()
		# the counter: 2.8 x 0.8, its front at z 0.75, a 1 m high body under a three-board top
		var c := Vector3(0, 0, 0.35); d.mid = c + Vector3(0, 0.5, 0); r.mid = d.mid; a.mid = d.mid
		d.board(_at(c + Vector3(0, 0.5, 0)), Vector3(2.72, 0.98, 0.72), 0.2, 0.002, false)
		for x in [-1.36, -0.46, 0.46, 1.36]: d.board(_at(c + Vector3(x, 0.5, 0.375)), Vector3(0.08, 1.0, 0.07), 1.0, 0.006)
		for x in [-1.36, 1.36]: d.board(_at(c + Vector3(x, 0.5, -0.365)), Vector3(0.08, 1.0, 0.07), 1.0, 0.006)
		for i in 3:
			var x: float = (i - 1) * 0.91; var w := 0.835
			for y in [0.07, 0.93]: d.board(_at(c + Vector3(x, y, 0.372)), Vector3(w, 0.13, 0.05), 1.0, 0.005)
			r.board(_at(c + Vector3(x, 0.5, 0.366)), Vector3(w, 0.73, 0.02), 0.9, 0.002, false)      # the painted panel, raised in the middle
			r.board(_at(c + Vector3(x, 0.5, 0.379)), Vector3(w - 0.13, 0.6, 0.022), 1.0, 0.011, false)
			for y in [0.07, 0.93]: for e in [-1.0, 1.0]: k.nail(_at(c + Vector3(x + e * (w * 0.5 - 0.03), y, 0.397)))
		for sd in [-1.0, 1.0]: for i in 6: d.board(_at(c + Vector3(sd * 1.385, 0.09 + i * 0.165, 0)), Vector3(0.022, 0.158, 0.66), 1.0)
		for i in 14: d.board(_at(c + Vector3(-1.3 + i * 0.2, 0.5, -0.385)), Vector3(0.194, 0.99, 0.022), 1.0)
		for i in 3: a.board(_at(Vector3(0, 1.04, 0.4 + (i - 1) * 0.333)), Vector3(3.0, 0.08, 0.328), 1.0, 0.009)
		for x in [-1.1, 0.0, 1.1]: a.board(_at(Vector3(x, 0.985, 0.4)), Vector3(0.09, 0.035, 0.8), 0.8)
		# the back: upright boards between posts, a cap, and two shelves on brackets
		var b := Vector3(0, 1.1, -0.9); a.mid = b
		a.board(_at(b), Vector3(2.74, 2.12, 0.29), 0.2, 0.002, false)
		for sg in [-1.0, 1.0]:
			for i in 13: a.board(_at(b + Vector3(-1.248 + i * 0.208, -0.02, sg * 0.155)), Vector3(0.202, 2.14, 0.022), 1.0)
			for i in 2: a.board(_at(b + Vector3(sg * 1.378, -0.02, -0.075 + i * 0.15)), Vector3(0.022, 2.14, 0.145), 1.0)
		for x in [-1.36, 1.36]: for z in [-0.15, 0.15]: a.board(_at(b + Vector3(x, -0.02, z)), Vector3(0.085, 2.15, 0.055), 0.9, 0.006)
		a.board(_at(b + Vector3(0, 1.075, 0)), Vector3(2.86, 0.05, 0.4), 1.05, 0.01)
		for y in [1.0, 1.6]:
			d.mid = Vector3(0, 0, -0.68)
			d.board(_at(Vector3(0, y, -0.68)), Vector3(2.7, 0.06, 0.4), 1.0, 0.008)
			for x in [-1.1, 0.0, 1.1]:
				d.board(_at(Vector3(x, y - 0.13, -0.705)), Vector3(0.04, 0.2, 0.04), 0.9)
				d.board(_at(Vector3(x, y - 0.12, -0.62), Vector3(-0.85, 0, 0)), Vector3(0.036, 0.24, 0.036), 0.9)
		_made.stand = _keep([[d.mesh(), wood("wood_dark")], [a.mesh(), wood("wood")], [r.mesh(), wood("terracotta")], [k.mesh(), TK.mat("iron")]])
	for e in _made.stand: TK.add(e[0], e[1], T, e[1] != TK.mat("iron"))
	return true

## one strip of the awning, 0.5 wide and 2.5 long, for the kit's unit box: cloth hanging a little between its three rails, a
## rolled hem front and back, a stitched seam along one side
static func strip(plain: Mesh) -> Mesh:
	if not ON: return plain
	return _once("strip", func() -> Mesh:
		const NZ := 12; const XS := [-0.25, -0.249, -0.236, -0.232, -0.08, 0.08, 0.25]
		var top := func(x: float, z: float) -> float:
			var sag := absf(sin(z / 2.5 * TAU)) * 0.013
			var seam := 0.005 if x < -0.234 and x > -0.2495 else 0.0
			var hem := 0.008 * maxf(0.0, 1.0 - pow((1.235 - absf(z)) / 0.02, 2.0)) if absf(z) > 1.2 else 0.0
			return 0.022 - sag + seam + hem - 0.004 * (1.0 - pow(x / 0.25, 2.0)) * absf(sin(z / 2.5 * TAU))
		var zs := [-1.25, -1.247]; for i in NZ + 1: zs.append(-1.215 + 2.43 * i / NZ)
		zs.insert(2, -1.235); zs.append_array([1.235, 1.247, 1.25])
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for side in 2:
			for i in zs.size(): for j in XS.size():
				var y: float = top.call(XS[j], zs[i]) - side * 0.012
				var e := 0.0008
				var g := Vector3((top.call(XS[j] + e, zs[i]) - top.call(XS[j] - e, zs[i])) / (2 * e), 0, (top.call(XS[j], zs[i] + e) - top.call(XS[j], zs[i] - e)) / (2 * e)).limit_length(1.2)
				st.set_normal((Vector3(-g.x * 0.5, 1, -g.z * 0.05) * (1 if side == 0 else -1) * Vector3(1, 1, 1)).normalized())
				st.add_vertex(Vector3(XS[j] / 0.5, y / 0.05, zs[i] / 2.5))
			var b0: int = side * zs.size() * XS.size()
			for i in zs.size() - 1: for j in XS.size() - 1:
				var a := b0 + i * XS.size() + j; var c := a + XS.size()
				for q in ([a, a + 1, c, a + 1, c + 1, c] if side == 0 else [a, c, a + 1, a + 1, c, c + 1]): st.add_index(q)
		return _keep([[L511.far(st.commit())]])[0][0])

# ------------------------------------------------------------------ tea tables
static func _turn(k: String, prof: Array, seg := 24) -> Mesh: return Look501._lathe("h691_" + k, prof, seg)

static func table(TK, T: Transform3D) -> bool:
	if not ON: return false
	TK.add(_turn("top", [0.0, 0.742, 0.5, 0.742, 0.54, 0.75, 0.575, 0.765, 0.597, 0.79, 0.6, 0.803, 0.594, 0.816, 0.58, 0.82, 0.565, 0.817, 0.553, 0.809, 0.0, 0.809], 40), TK.mat("wood"), T)
	TK.add(_turn("leg", [0.0, 0.0, 0.29, 0.0, 0.3, 0.012, 0.296, 0.03, 0.27, 0.042, 0.16, 0.058, 0.09, 0.085, 0.055, 0.14, 0.048, 0.19, 0.066, 0.205, 0.07, 0.222, 0.06, 0.238, 0.046, 0.25, 0.05, 0.4, 0.058, 0.52, 0.05, 0.585, 0.066, 0.6, 0.07, 0.615, 0.06, 0.632, 0.06, 0.66, 0.11, 0.715, 0.2, 0.74, 0.0, 0.742], 24), TK.mat("brass"), T)
	TK.add(TK.G503.pick("teapot", TK.sphere_mesh()), TK.mat("teal"), T * TK.tf(Vector3(0.1, 0.94, 0), Vector3(0.28, 0.24, 0.28)), false)
	if not _made.has("spout"):
		var k := P532.Kit532.new()
		for i in 5:      # the spout narrows as it rises
			var u := i / 5.0; var w := (i + 1.0) / 5.0
			k.tube("n", [_spout(u), _spout((u + w) * 0.5), _spout(w)], lerpf(0.031, 0.014, u), 10)
		k.tube("n", [Vector3(-0.012, 0.995, 0), Vector3(-0.075, 1.0, 0), Vector3(-0.102, 0.96, 0), Vector3(-0.09, 0.905, 0), Vector3(-0.025, 0.88, 0)], 0.01, 8)
		_made.spout = L511.far(k.meshes()["n"])
	TK.add(_made.spout, TK.mat("teal"), T, false)
	for s in [-1, 1]:
		TK.add(_turn("cup", [0.0, 0.0, 0.085, 0.004, 0.092, 0.011, 0.088, 0.014, 0.05, 0.01, 0.03, 0.013, 0.034, 0.018, 0.05, 0.04, 0.058, 0.075, 0.061, 0.095, 0.058, 0.097, 0.054, 0.09, 0.045, 0.045, 0.0, 0.035], 18), TK.mat("plaster"), T * TK.tf(Vector3(-0.25 * s, 0.81, 0.3 * s)), false)
		var at: Transform3D = T * TK.tf(Vector3(1.0 * s, 0, 0))
		TK.add(_turn("stool", [0.0, 0.0, 0.17, 0.0, 0.18, 0.008, 0.18, 0.045, 0.165, 0.055, 0.14, 0.09, 0.12, 0.16, 0.118, 0.22, 0.14, 0.3, 0.165, 0.335, 0.18, 0.345, 0.18, 0.39, 0.17, 0.4, 0.0, 0.4], 20), TK.mat("wood_dark"), at)
		TK.add(_turn("ring", [0.12, 0.175, 0.127, 0.178, 0.129, 0.19, 0.127, 0.202, 0.12, 0.205], 20), TK.mat("brass"), at, false)
	return true

static func _spout(u: float) -> Vector3: return Vector3(0.215 + 0.115 * u, 0.905 + 0.115 * u + 0.03 * u * u - 0.012 * sin(u * PI), 0)

# ------------------------------------------------------------------ rugs
const RUG := """
shader_type spatial;
uniform sampler2D yarn : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 c1 : source_color; uniform vec3 c2 : source_color; uniform vec3 cream : source_color;
uniform vec2 size;
void fragment() {
	vec2 m = UV * size;
	vec3 w = texture(yarn, UV).rgb;
	vec3 c = c1 * w.r + c2 * w.g + cream * w.b + vec3(0.02, 0.018, 0.03) * clamp(1.0 - w.r - w.g - w.b, 0.0, 1.0);
	if (UV2.x > 0.5) c = cream * mix(0.62, 1.0, UV2.y);      // the fringe
	else {
		// ribs of the weave, every second one half a step on; gone before they could shimmer
		float px = max(fwidth(m.x), fwidth(m.y));
		float k = clamp(0.0035 / px - 0.5, 0.0, 1.0);
		vec2 q = m * vec2(1.0 / 0.012, 1.0 / 0.009); float row = floor(q.y);
		float rx = fract(q.x + 0.5 * mod(row, 2.0)) - 0.5, ry = fract(q.y) - 0.5;
		c *= 1.0 - 0.4 * k * (rx * rx + ry * ry) * 2.0;
		NORMAL_MAP = vec3(0.5 + rx * 0.35 * k, 0.5 + ry * 0.35 * k, 1.0);
		float v = sin(m.x * 7.0 + sin(m.y * 3.0)) * sin(m.y * 9.0 + 1.0);
		c *= 0.97 + 0.05 * v - 0.12 * smoothstep(0.45, 0.0, length((UV - 0.5) * vec2(1.0, 1.3))) * 0.6;      // walked paler and duller in the middle
	}
	ALBEDO = c; ROUGHNESS = 0.95; SPECULAR = 0.15;
}
"""

static func rug(TK, T: Transform3D, w: float, d: float, c1: String, c2: String) -> bool:
	if not ON: return false
	var key := "rug_%.2f_%.2f" % [w, d]
	var m: Mesh = _once(key, _rug_mesh.bind(w, d))
	var mk := "%s_%s_%s" % [key, c1, c2]
	if not _made.has(mk):
		if not _made.has("rsh"): var sh := Shader.new(); sh.code = RUG; _made.rsh = sh
		var rm := ShaderMaterial.new(); rm.shader = _made.rsh
		rm.set_shader_parameter("yarn", load("res://scripts/level/heap691/rug.png")); rm.set_shader_parameter("size", Vector2(w, d))
		rm.set_shader_parameter("c1", TK.CLOTH[c1]); rm.set_shader_parameter("c2", TK.CLOTH[c2]); rm.set_shader_parameter("cream", TK.CLOTH.cream if c1 != "cream" and c2 != "cream" else Color(0.55, 0.36, 0.2))
		_made[mk] = rm
	TK.add(m, _made[mk], T, false)
	return true

static func _rug_mesh(w: float, d: float) -> Mesh:
	const NX := 24; const NZ := 16; const H := 0.03
	var rng := RandomNumberGenerator.new(); rng.seed = 6916
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# the top, its rim rolling over to the floor; the long edges wander a little
	var xs := [0.0, 0.0, 0.004]; for i in range(1, NX): xs.append(w * i / NX)
	xs.append_array([w - 0.004, w, w])
	var zs := [0.0, 0.0, 0.004]; for i in range(1, NZ): zs.append(d * i / NZ)
	zs.append_array([d - 0.004, d, d])
	for i in zs.size(): for j in xs.size():
		var ex := mini(j, xs.size() - 1 - j); var ez := mini(i, zs.size() - 1 - i); var e := mini(ex, ez)
		var x: float = xs[j] - w * 0.5; var z: float = zs[i] - d * 0.5
		var y: float = H * (0.0 if e == 0 else 0.6 if e == 1 else 1.0)
		z += sin(x * 5.0 + d) * 0.006 * z / d * 2.0; x += sin(z * 6.0 + w) * 0.005 * x / w * 2.0
		var nm := Vector3.UP
		if e < 2: nm = Vector3((signf(x) if ex < 2 else 0.0), 0.35 + 0.6 * e, (signf(z) if ez < 2 else 0.0)).normalized()
		st.set_normal(nm); st.set_tangent(Plane(1, 0, 0, 1)); st.set_uv(Vector2(xs[j] / w, zs[i] / d)); st.set_uv2(Vector2.ZERO)
		st.add_vertex(Vector3(x, y, z))
	for i in zs.size() - 1: for j in xs.size() - 1:
		var a: int = i * xs.size() + j; var c: int = a + xs.size()
		for q in [a, a + 1, c, a + 1, c + 1, c]: st.add_index(q)
	# the fringe: knotted tassels lying on the floor at both short ends
	var b: int = zs.size() * xs.size(); var n := int(d / 0.034)
	for sg in [-1.0, 1.0]: for i in n:
		var z := -d * 0.5 + (i + 0.5) * d / n; var ln := rng.randf_range(0.075, 0.1); var sw := rng.randf_range(-0.014, 0.014)
		var x: float = sg * (w * 0.5 + sin(z * 6.0 + w) * 0.005 - 0.003)
		for q in [[0.0, 0.004, 0.015, 0.75], [0.018, 0.009, 0.021, 1.0], [0.03, 0.005, 0.014, 0.6], [1.0, 0.013, 0.006, 0.9]]:      # [along, half width, height, shade]
			var ax: float = x + sg * (q[0] if q[0] < 0.5 else ln)
			for s in [-1.0, 0.0, 1.0]:
				st.set_normal(Vector3(0, 1, s * 0.8).normalized()); st.set_tangent(Plane(1, 0, 0, 1)); st.set_uv(Vector2.ZERO); st.set_uv2(Vector2(1.0, q[3]))
				st.add_vertex(Vector3(ax, q[2] if s == 0.0 else 0.002, z + s * q[1] + sw * (q[0] if q[0] > 0.5 else 0.0)))
		for r in 3: for s in 2:
			var a: int = b + r * 3 + s
			for q in ([a, a + 1, a + 3, a + 1, a + 4, a + 3] if sg < 0.0 else [a, a + 3, a + 1, a + 1, a + 3, a + 4]): st.add_index(q)
		b += 12
	return L511.far(st.commit())
