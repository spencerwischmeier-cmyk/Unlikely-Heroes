extends RefCounted
## env361 kit: small batched wall and roof dressing (no colliders, no lights, no instance uniforms).
## Everything is added to one `Batch` (look52_kit.gd: one MultiMesh per mesh+material) in world space, so a whole area's
## extras cost a handful of draws. A `Wall` is a frame on a vertical face: `o` is the face's bottom-centre point, `n` the
## outward horizontal normal, `u` runs along the face (u = UP x n), `w` x `h` its size. Local (a, b, c) = along, up, out.
## Pieces stand at most ~0.45 m off the face, so they never block a route or the camera's view of the play space.

const G936 := preload("res://scripts/level/g936/g936.gd")
const K := preload("res://scripts/level/yard/look52_kit.gd")
const Y := preload("res://scripts/level/yard/yard_kit.gd")
const R496 := preload("res://scripts/level/react496/react496_rec.gd")   # react496: which batch instances make up a pipe, a vent, a shutter
const K565 := preload("res://scripts/level/kit565/kit565.gd")
const W564 := preload("res://scripts/level/wall564/wall564.gd")
const C509 := preload("res://scripts/level/cloth509/cloth509.gd")   # cloth509: garments on the washing lines (PC)
const Leaf := preload("res://scripts/level/leaf502/leaf502.gd")   # leaf502: real leaves in place of the green balls (PC)
const G657 := preload("res://scripts/level/g657/g657.gd")   # g657: soft contact shade on the wall behind flat pieces (PC)
const T574 := preload("res://scripts/level/tarp574/tarp574.gd")
const Img := preload("res://scripts/level/img495/img495.gd")   # img495: shadows for the bigger pieces, finer code-made textures (PC)

## Colour-sharing batch: plain painted pieces (a flat colour, no texture, no emission) of one mesh and one rough/metal pair share
## ONE MultiMesh and ONE white vertex-colour material, each instance carrying its own colour. Textured, glowing or two-sided
## pieces keep their own batch. Cuts the draw count of a dressed building to a handful.
class CBatch extends K.Batch:
	var cols := {}      # key -> Array[Color] (only for merged groups)
	static var _shared := {}
	static func _plain(m: Material) -> bool:
		var sm := m as StandardMaterial3D
		if sm == null: return false
		return sm.albedo_texture == null and not sm.emission_enabled and sm.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED \
			and sm.cull_mode == BaseMaterial3D.CULL_BACK and sm.shading_mode == BaseMaterial3D.SHADING_MODE_PER_PIXEL and not sm.backlight_enabled
	static func _white(rough: float, metal: float) -> StandardMaterial3D:
		var k := "%.2f|%.2f" % [rough, metal]
		if _shared.has(k): return _shared[k]
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true; m.vertex_color_is_srgb = true; m.albedo_color = Color(1, 1, 1); m.roughness = rough; m.metallic = metal
		_shared[k] = m
		return m
	func add(key: String, mesh: Mesh, mat: Material, xf: Transform3D) -> void:
		mesh = T574.shape(key, K565.shape(key, W564.shape(key, mesh)))   # wall564, kit565, tarp574
		if _plain(mat):
			var sm := mat as StandardMaterial3D
			var mt := 0.4 if sm.metallic > 0.2 else 0.0      # two surface classes: painted metal, matt paint
			var rg := 0.5 if mt > 0.0 else 0.75
			var gk := "c%d_%.2f_%.2f" % [mesh.get_instance_id(), rg, mt]
			if not xfs.has(gk): xfs[gk] = []; mats[gk] = _white(rg, mt); meshes[gk] = mesh; cols[gk] = []
			xfs[gk].append(xf); cols[gk].append(sm.albedo_color)
			R496.note(key, gk, xf)
			return
		super.add(key, mesh, mat, xf)
		R496.note(key, key, xf)
	func flush(host: Node3D, shadows := false, vis_end := 120.0) -> int:
		var n := 0
		if not shadows: Img.cast(host, self, vis_end)
		for k in xfs:
			var a: Array = xfs[k]
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
			var has_c: bool = cols.has(k)
			mm.use_colors = has_c
			mm.mesh = meshes[k]; mm.instance_count = a.size()
			for i in a.size():
				mm.set_instance_transform(i, a[i])
				if has_c: mm.set_instance_color(i, cols[k][i])
			var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mats[k]
			mi.name = "E361_" + k.replace("|", "_")
			mi.set_meta("xforms", a)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = vis_end; mi.visibility_range_end_margin = 8.0
			host.add_child(mi)
			n += a.size()
		xfs.clear(); cols.clear()
		return n

class Wall:
	var o: Vector3
	var n: Vector3
	var u: Vector3
	var w: float
	var h: float
	var rng := RandomNumberGenerator.new()
	var steam: Array = []     # world points where a vent should breathe (the area script adds the emitters)
	func _init(origin: Vector3, normal: Vector3, width: float, height: float, seed_ := 1) -> void:
		o = origin; n = normal.normalized(); u = Vector3.UP.cross(n).normalized(); w = width; h = height
		rng.seed = seed_
	func p(a: float, b: float, c := 0.0) -> Vector3:
		return o + u * a + Vector3.UP * b + n * c
	## basis with x along the wall, y up, z out, scaled (sx, sy, sz)
	func basis(sx: float, sy: float, sz: float) -> Basis:
		return Basis(u * sx, Vector3.UP * sy, n * sz)

static var _cache := {}
static var _cyl: CylinderMesh
static var _sph: SphereMesh

static func ucyl() -> CylinderMesh:   # 1 m long, 1 m across, 8 sides, axis = local Y
	if _cyl == null:
		_cyl = CylinderMesh.new(); _cyl.top_radius = 0.5; _cyl.bottom_radius = 0.5; _cyl.height = 1.0
		_cyl.radial_segments = 8; _cyl.rings = 1; _cyl.cap_top = true; _cyl.cap_bottom = false; W564.rod(_cyl)
	return _cyl

static var _low: SphereMesh
static func ulow() -> SphereMesh:   # leaves, blooms and vine bits: a tiny low-poly blob (about 16 triangles)
	if _low == null:
		_low = SphereMesh.new(); _low.radius = 0.5; _low.height = 1.0; _low.radial_segments = 5; _low.rings = 2
	return _low

static func usph() -> SphereMesh:
	if _sph == null:
		_sph = SphereMesh.new(); _sph.radius = 0.5; _sph.height = 1.0; _sph.radial_segments = 8; _sph.rings = 4
	return _sph

# ------------------------------------------------------------------ materials (cached)
static func paint(key: String, col: Color, rough := 0.7, metal := 0.0) -> StandardMaterial3D:
	return K.flat_mat("e361_" + key, col, rough, metal)

static func glow(key: String, col: Color, energy := 3.0) -> StandardMaterial3D:
	var k := "e361g_" + key
	if _cache.has(k): return _cache[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = col; m.emission_enabled = true; m.emission = col; m.emission_energy_multiplier = energy
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cache[k] = m
	return m

static func cloth(key: String, col: Color) -> StandardMaterial3D:
	var k := "e361c_" + key
	if _cache.has(k): return _cache[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = col; m.roughness = 0.92; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.backlight_enabled = true; m.backlight = col * 0.35
	_cache[k] = m
	return m

## striped awning cloth: `n` stripes of col and cream across the width
static func stripe_mat(col: Color, cream := Color(0.95, 0.9, 0.78)) -> StandardMaterial3D:
	var k := "e361s_%s" % col.to_html(false)
	if _cache.has(k): return _cache[k]
	var q := Img.tex_k()
	var img := Image.create(64 * q, 8, false, Image.FORMAT_RGB8)
	for x in 64 * q:
		var c := col if (x / (8 * q)) % 2 == 0 else cream
		var edge := 0.88 if x % (8 * q) < q else 1.0
		for y in 8: img.set_pixel(x, y, Color(c.r * edge, c.g * edge, c.b * edge))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img); m.roughness = 0.9; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.backlight_enabled = true; m.backlight = Color(0.3, 0.25, 0.2)
	_cache[k] = m
	return m

## a window with frame and mullions, `lit` = warm light behind the glass, else sky-blue dark glass. Alpha-free.
static func window_mat(lit: bool, tint := Color(0.2, 0.4, 0.5)) -> StandardMaterial3D:
	var k := "e361w_%s_%s" % [lit, tint.to_html(false)]
	if _cache.has(k): return _cache[k]
	var W := 48; var H := 72
	var q := Img.tex_k()
	var img := Image.create(W * q, H * q, false, Image.FORMAT_RGB8)
	for py in H * q:
		var y: float = float(py) / q
		for px in W * q:
			var x: float = float(px) / q
			var fx := minf(x, W - 1.0 / q - x); var fy := minf(y, H - 1.0 / q - y)
			var c: Color
			if fx < 3 or fy < 3: c = Color(0.93, 0.9, 0.82)                         # frame
			elif absf(x - W / 2) < (2 if q == 1 else 1.75) or absf(y - int(H * 0.38)) < (2 if q == 1 else 1.75): c = Color(0.9, 0.87, 0.78)   # mullions
			else:
				var t := float(y) / H
				if lit: c = Color(0.92, 0.66, 0.36).lerp(Color(0.8, 0.42, 0.22), t)
				else: c = tint.lerp(tint * 0.45, t) + Color(0.08, 0.1, 0.12) * (1.0 - t) * (1.0 if fmod(x + y, 17.0) < 6 else 0.4)
				if x < 14 and not lit and y < H * 0.4: c = c.lerp(Color(0.8, 0.9, 0.95), 0.25)   # a soft sky glint
				if lit and (x < W * 0.28 or x > W * 0.72) and y < H * 0.8: c = c.lerp(Color(0.55, 0.28, 0.2), 0.55)  # curtains
				if lit and y > H * 0.82: c = c.lerp(Color(0.35, 0.2, 0.15), 0.5)   # sill-side shade
			img.set_pixel(px, py, c)
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img); m.roughness = 0.35 if not lit else 0.7
	if lit:
		m.emission_enabled = true; m.emission_texture = m.albedo_texture; m.emission_energy_multiplier = 0.4
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_cache[k] = m
	return m

## corrugated sheet patch: ribs run vertically
static func tin_mat(col: Color) -> StandardMaterial3D:
	var k := "e361t_%s" % col.to_html(false)
	if _cache.has(k): return _cache[k]
	var q := Img.tex_k()
	var img := Image.create(32 * q, 8, false, Image.FORMAT_RGB8)
	for x in 32 * q:
		var s := 0.82 + 0.18 * (0.5 + 0.5 * sin(x / (32.0 * q) * TAU * 4.0))
		for y in 8: img.set_pixel(x, y, Color(col.r * s, col.g * s, col.b * s))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img); m.roughness = 0.55; m.metallic = 0.5
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_cache[k] = m
	return m

# ------------------------------------------------------------------ pieces
static func _t(W: Wall, a: float, b: float, c: float, sx: float, sy: float, sz: float) -> Transform3D:
	return Transform3D(W.basis(sx, sy, sz), W.p(a, b, c))

## plain box on the face: centre (a, b), standing `d` out, size sx x sy x d
static func slab(B, W: Wall, key: String, m: Material, a: float, b: float, sx: float, sy: float, d: float, c0 := 0.0) -> void:
	B.add(key, K.ubox(), m, _t(W, a, b, c0 + d * 0.5, sx, sy, d))

## a quad on the face, standing `c` out
static func quad(B, W: Wall, key: String, m: Material, a: float, b: float, sx: float, sy: float, c := 0.03) -> void:
	B.add(key, K.uquad(), m, _t(W, a, b, c, sx, sy, 1.0))

## g657: the soft shade a piece sx x sy leaves on the face behind it
static func _shade(B, W: Wall, kind: String, a: float, b: float, sx: float, sy: float) -> void:
	B.add("g657_" + kind, G657.quad(), G657.mat(kind), G657.behind(_t(W, 0.0, 0.0, 0.0, 1.0, 1.0, 1.0), Vector3(a, b, 0.0), sx, sy))

static func pipe_v(B, W: Wall, a: float, b0: float, b1: float, r := 0.09, m: Material = null, off := 0.0) -> void:
	if m == null: m = Y.mat("steel")
	var c := r + 0.07 + off
	B.add("pipe_" + str(m.get_instance_id()), ucyl(), m, Transform3D(Basis(W.u * (r * 2.0), Vector3.UP * (b1 - b0), W.n * (r * 2.0)), W.p(a, (b0 + b1) * 0.5, c)))
	var bk := paint("bracket", Color(0.18, 0.19, 0.21), 0.6, 0.6)
	var y := b0 + 0.5
	while y < b1 - 0.2:
		slab(B, W, "brk", bk, a, y, r * 2.8, 0.12, c - r * 0.2)
		y += 1.6
	# elbow stub at the foot and a cap at the top
	B.add("pipe_cap" + str(m.get_instance_id()), usph(), m, Transform3D(Basis(W.u * (r * 2.3), Vector3.UP * (r * 1.6), W.n * (r * 2.3)), W.p(a, b1, c)))

static func pipe_h(B, W: Wall, b: float, a0: float, a1: float, r := 0.07, m: Material = null) -> void:
	if m == null: m = Y.mat("steel")
	var c := r + 0.07
	# a horizontal cylinder: local Y -> along u (x = up, y = u, z = -n keeps it a proper rotation)
	var bs := Basis(Vector3.UP * (r * 2.0), W.u * (a1 - a0), -W.n * (r * 2.0))
	B.add("pipeh_" + str(m.get_instance_id()), ucyl(), m, Transform3D(bs, W.p((a0 + a1) * 0.5, b, c)))
	var bk := paint("bracket", Color(0.18, 0.19, 0.21), 0.6, 0.6)
	var x := a0 + 0.6
	while x < a1 - 0.3:
		slab(B, W, "brk", bk, x, b, 0.12, r * 2.8, c - r * 0.2)
		x += 1.8

## a sagging cable from (a0, b0) to (a1, b1) sagging `sag`, with `segs` straight pieces
static func cable(B, W: Wall, a0: float, b0: float, a1: float, b1: float, sag := 0.2, segs := 6, c := 0.1, wid := 0.022) -> void:
	var cm: Material = paint("cable", Color(0.08, 0.08, 0.09), 0.3, 0.2)
	var prev := W.p(a0, b0, c)
	for i in range(1, segs + 1):
		var t := float(i) / segs
		var q := W.p(lerpf(a0, a1, t), lerpf(b0, b1, t) - sag * 4.0 * t * (1.0 - t), c)
		B.add("cable", K.ubox(), cm, K.beam_tf(prev, q, wid))
		prev = q
	var ins := paint("insul", Color(0.8, 0.78, 0.7), 0.5)
	slab(B, W, "insul", ins, a0, b0, 0.1, 0.1, c + 0.03)
	slab(B, W, "insul", ins, a1, b1, 0.1, 0.1, c + 0.03)

## a window `ww` x `wh` with sill and, optionally, shutters, a flower box or a small awning
static func window(B, W: Wall, a: float, b: float, ww: float, wh: float, lit := false, shutters := false, flowers := false, awning := Color(0, 0, 0, 0), trim := Color(0.93, 0.9, 0.82)) -> void:
	var gm: Material = G936.pane(lit) if G936.ON else null
	if gm == null: gm = window_mat(lit)
	quad(B, W, "win_%s" % lit, gm, a, b, ww, wh, 0.045)
	if G657.on(): _shade(B, W, "panel", a, b, ww + (0.74 if shutters else 0.2), wh + (0.0 if shutters else 0.2))
	var tm := paint("trim_" + trim.to_html(false), trim, 0.75)
	slab(B, W, "sill_" + trim.to_html(false), tm, a, b - wh * 0.5 - 0.04, ww + 0.28, 0.1, 0.2)
	slab(B, W, "lintel_" + trim.to_html(false), tm, a, b + wh * 0.5 + 0.05, ww + 0.2, 0.1, 0.1)
	if shutters:
		var sm := paint("shut", Color(0.2, 0.42, 0.4), 0.8)
		for sgn in [-1.0, 1.0]:
			slab(B, W, "shut", sm, a + sgn * (ww * 0.5 + 0.2), b, 0.34, wh, 0.07, 0.03)
			for k in 3:
				slab(B, W, "shutslat", paint("shutd", Color(0.14, 0.3, 0.3), 0.8), a + sgn * (ww * 0.5 + 0.2), b - wh * 0.3 + k * wh * 0.3, 0.3, 0.04, 0.03, 0.1)
	if flowers:
		Leaf.note("box", W.p(a, b - wh * 0.5), W.n)
		var bm := paint("box", Color(0.45, 0.28, 0.16), 0.85)
		slab(B, W, "fbox", bm, a, b - wh * 0.5 - 0.22, ww * 0.95, 0.2, 0.28, 0.06)
		var rr := W.rng
		for i in 5:
			var fa := a + (i - 2) * ww * 0.2 + rr.randf_range(-0.05, 0.05)
			B.add("fleaf", Leaf.dome(i) if Leaf.on() else usph(), paint("leaf", Color(0.3, 0.55, 0.24), 0.8), _t(W, fa, b - wh * 0.5 - 0.06, 0.2, 0.26, 0.22, 0.22))
			var fc: Color = [Color(0.95, 0.4, 0.45), Color(1.0, 0.8, 0.3), Color(0.95, 0.95, 0.9), Color(0.7, 0.45, 0.9)][rr.randi() % 4]
			B.add("fbloom_%s" % fc.to_html(false), Leaf.bloom() if Leaf.on() else ulow(), paint("bloom_" + fc.to_html(false), fc, 0.6), _t(W, fa + rr.randf_range(-0.04, 0.04), b - wh * 0.5 + 0.03, 0.25, 0.1, 0.1, 0.1))
	if awning.a > 0.0:
		awning_at(B, W, a, b + wh * 0.5 + 0.2, ww + 0.5, 0.75, awning)

## a sloped striped awning of width `aw`, projecting `proj`, its top edge on the wall at height `b`
static func awning_at(B, W: Wall, a: float, b: float, aw: float, proj: float, col: Color) -> void:
	var sm := stripe_mat(col)
	var top := W.p(a, b, 0.08); var bot := W.p(a, b - proj * 0.45, proj)
	var d := bot - top
	# quad: x along u, y along the slope, z = its normal
	var ny := d.normalized()
	var nz := W.u.cross(ny).normalized()
	var xf := Transform3D(Basis(W.u * aw, ny * d.length(), nz), (top + bot) * 0.5)
	B.add("awn_" + col.to_html(false), K.uquad(), sm, xf)
	# scalloped front lip
	var lip := paint("lip_" + col.to_html(false), col, 0.85)
	B.add("awnlip_" + col.to_html(false), K.ubox(), lip, Transform3D(Basis(W.u * aw, Vector3.UP * 0.1, W.n * 0.04), bot - Vector3.UP * 0.04))
	# two thin arms
	var am := paint("arm", Color(0.2, 0.2, 0.22), 0.5, 0.6)
	for sgn in [-1.0, 1.0]:
		B.add("awnarm", K.ubox(), am, K.beam_tf(W.p(a + sgn * (aw * 0.5 - 0.1), b - proj * 0.5, 0.05), bot + W.u * sgn * (aw * 0.5 - 0.1) - Vector3.UP * 0.05, 0.03))

## a wall lamp: arm, shade and a glowing bulb (no light node)
static func lamp(B, W: Wall, a: float, b: float, col := Color(1.0, 0.82, 0.5)) -> void:
	# brass bracket and a round glass globe under a small cap (reads as a lantern, not a dark box)
	var br := paint("lampbrass", Color(0.62, 0.5, 0.3), 0.45, 0.6)
	slab(B, W, "lampbk", br, a, b + 0.14, 0.07, 0.07, 0.05)
	slab(B, W, "lamparm", br, a, b + 0.2, 0.04, 0.04, 0.3, 0.03)
	B.add("lampcap", usph(), br, Transform3D(Basis(W.u * 0.17, Vector3.UP * 0.09, W.n * 0.17), W.p(a, b + 0.17, 0.34)))
	B.add("lampbulb", usph(), glow("lamp", col, 2.2), Transform3D(Basis(W.u * 0.24, Vector3.UP * 0.24, W.n * 0.24), W.p(a, b, 0.34)))

## a louvred vent box: grey-blue casing, dark frame, slats; `steam` marks a wisp point above it
static func vent_box(B, W: Wall, a: float, b: float, s := 0.8, steam := false) -> void:
	if steam: W.steam.append(W.p(a, b + s * 0.4, 0.5))
	slab(B, W, "ventbox", paint("ventbox", Color(0.5, 0.56, 0.62), 0.55, 0.3), a, b, s, s * 0.75, 0.3)
	slab(B, W, "ventframe", paint("ventframe", Color(0.2, 0.22, 0.26), 0.6, 0.3), a, b, s * 0.82, s * 0.6, 0.06, 0.28)
	for k in 5:
		slab(B, W, "ventslat", paint("ventslat", Color(0.1, 0.11, 0.13), 0.6), a, b + (k - 2) * s * 0.11, s * 0.74, s * 0.035, 0.05, 0.31)

## a fixed ladder: two rails and rungs, from b0 to b1
static func ladder(B, W: Wall, a: float, b0: float, b1: float) -> void:
	var m := paint("ladder", Color(0.62, 0.58, 0.5), 0.5, 0.5)
	for sgn in [-1.0, 1.0]:
		slab(B, W, "rail", m, a + sgn * 0.22, (b0 + b1) * 0.5, 0.05, b1 - b0, 0.06, 0.12)
	var y := b0 + 0.3
	while y < b1 - 0.1:
		slab(B, W, "rung", m, a, y, 0.44, 0.035, 0.035, 0.14)
		y += 0.32

## laundry on a line from a0 to a1 at height b: several hung cloth quads
static func laundry(B, W: Wall, a0: float, a1: float, b: float, seed_ := 0) -> void:
	var rr := RandomNumberGenerator.new(); rr.seed = seed_ + 91
	cable(B, W, a0, b, a1, b, 0.12, 8, 0.3, 0.02)
	if C509.LOG: print("[cloth509] wall ", W.p((a0 + a1) * 0.5, b), " normal ", W.n)
	var cols := [Color(0.95, 0.9, 0.82), Color(0.3, 0.55, 0.75), Color(0.9, 0.4, 0.35), Color(0.95, 0.8, 0.3), Color(0.55, 0.75, 0.55), Color(0.85, 0.55, 0.7)]
	var x := a0 + 0.35
	while x < a1 - 0.3:
		var sw := rr.randf_range(0.32, 0.6); var sh := rr.randf_range(0.45, 0.8)
		var t := (x - a0) / (a1 - a0)
		var sag := 0.12 * 4.0 * t * (1.0 - t)
		var c: Color = cols[rr.randi() % cols.size()]
		var cm: Material = cloth("l_" + c.to_html(false), c)
		if C509.on():      # its own batch for each kind of garment
			var g: Mesh = C509.garment(sw / sh, int(sw * 997.0), true)
			B.add("laundry_%s_%s" % [c.to_html(false), g.resource_name], g, Leaf.shaded(cm), _t(W, x, b - sag - sh * 0.5 - 0.02, 0.3, sw, sh, 1.0))
		else: B.add("laundry_" + c.to_html(false), K.uquad(), cm, _t(W, x, b - sag - sh * 0.5 - 0.02, 0.3, sw, sh, 1.0))
		x += sw + rr.randf_range(0.12, 0.35)

## ivy: clusters of leaf blobs climbing from b0 to b1 around a
static func ivy(B, W: Wall, a: float, b0: float, b1: float, spread := 0.5, seed_ := 0) -> void:
	var rr := RandomNumberGenerator.new(); rr.seed = seed_ + 17
	var greens := [Color(0.2, 0.46, 0.2), Color(0.28, 0.56, 0.24), Color(0.36, 0.62, 0.28)]
	var n := int((b1 - b0) * 7.0)
	Leaf.note("ivy", W.p(a, (b0 + b1) * 0.5), W.n)
	for i in n:
		var t := float(i) / maxf(n - 1, 1)
		var aa := a + rr.randf_range(-spread, spread) * (1.0 - t * 0.4)
		var bb := lerpf(b0, b1, t) + rr.randf_range(-0.1, 0.1)
		var g: Color = greens[rr.randi() % 3]
		var s := rr.randf_range(0.2, 0.38)
		B.add("ivy_" + g.to_html(false), Leaf.pad(i) if Leaf.on() else ulow(), paint("ivy_" + g.to_html(false), g, 0.85), _t(W, aa, bb, 0.08 + s * 0.2, s * 1.2, s * 0.9, s * 0.5))
		if G657.on(): _shade(B, W, "leaf", aa, bb, s * 1.2, s * 0.9)

## horizontal band of trim along the face (breaks up a blank slab)
static func band(B, W: Wall, key: String, col: Color, b: float, hgt := 0.28, a0 := 0.0, a1 := -1.0, d := 0.08) -> void:
	var e := a1 if a1 > 0.0 else W.w
	slab(B, W, "band_" + key, paint("band_" + key, col, 0.75), (a0 + e) * 0.5 - W.w * 0.5, b, e - a0, hgt, d)

## a patch of corrugated tin, tilted a little for a patched-up look
static func tin(B, W: Wall, a: float, b: float, sx: float, sy: float, col: Color, roll := 0.0) -> void:
	var bs := W.basis(sx, sy, 1.0) * Basis(Vector3(0, 0, 1), roll)
	B.add("tin_" + col.to_html(false), K.uquad(), tin_mat(col), Transform3D(bs, W.p(a, b, 0.05)))
	slab(B, W, "tinrivet", paint("rivet", Color(0.25, 0.22, 0.2), 0.5, 0.5), a, b, sx * 0.94, 0.05, 0.02, 0.05)

# ------------------------------------------------------------------ round 2 pieces
## wooden trellis: two rails, uprights and a diagonal lattice, with a few leaf clusters climbing it
static func trellis(B, W: Wall, a: float, b0: float, b1: float, ww := 1.6, seed_ := 0) -> void:
	var rr := RandomNumberGenerator.new(); rr.seed = seed_ + 31
	var wood := paint("trellis", Color(0.6, 0.45, 0.3), 0.85)
	var h := b1 - b0
	for sgn in [-1.0, 1.0]:
		slab(B, W, "trl_up", wood, a + sgn * ww * 0.5, b0 + h * 0.5, 0.07, h, 0.07, 0.04)
	for k in 3:
		slab(B, W, "trl_rail", wood, a, b0 + h * (0.04 + k * 0.46), ww + 0.1, 0.07, 0.07, 0.04)
	var rows := int(h / 0.45)
	for i in rows:
		var y := b0 + 0.3 + i * 0.45
		if y + 0.4 > b1: break
		var d1 := W.p(a - ww * 0.5, y, 0.07); var d2 := W.p(a + ww * 0.5, y + 0.4, 0.07)
		B.add("trl_x", K.ubox(), wood, K.beam_tf(d1, d2, 0.035))
		var d3 := W.p(a + ww * 0.5, y, 0.07); var d4 := W.p(a - ww * 0.5, y + 0.4, 0.07)
		B.add("trl_x", K.ubox(), wood, K.beam_tf(d3, d4, 0.035))
	ivy(B, W, a + rr.randf_range(-0.2, 0.2), b0 + 0.1, b0 + h * rr.randf_range(0.55, 0.9), ww * 0.4, seed_)

## wall-hung planter: bracket, trough, leaves and blooms
static func planter(B, W: Wall, a: float, b: float, w := 1.0, seed_ := 0) -> void:
	var rr := RandomNumberGenerator.new(); rr.seed = seed_ + 53
	var tm := paint("pl_trough", Color(0.55, 0.34, 0.22), 0.85)
	var br := paint("pl_bracket", Color(0.2, 0.22, 0.24), 0.5, 0.5)
	for sgn in [-1.0, 1.0]:
		slab(B, W, "pl_brk", br, a + sgn * w * 0.38, b - 0.2, 0.05, 0.3, 0.22, 0.02)
	slab(B, W, "pl_box", tm, a, b, w, 0.28, 0.32, 0.02)
	var n := int(w / 0.26) + 1
	Leaf.note("planter", W.p(a, b), W.n)
	for i in n:
		var fa := a + (i - (n - 1) * 0.5) * (w / maxf(n - 1, 1)) * 0.92
		B.add("pl_leaf", Leaf.dome(i) if Leaf.on() else ulow(), paint("leaf", Color(0.3, 0.55, 0.24), 0.8), _t(W, fa, b + 0.22, 0.2, 0.36, 0.32, 0.3))
		var fc: Color = [Color(0.95, 0.4, 0.45), Color(1.0, 0.8, 0.3), Color(0.95, 0.95, 0.9), Color(0.7, 0.45, 0.9)][rr.randi() % 4]
		B.add("fbloom_%s" % fc.to_html(false), Leaf.bloom() if Leaf.on() else ulow(), paint("bloom_" + fc.to_html(false), fc, 0.6), _t(W, fa + rr.randf_range(-0.05, 0.05), b + 0.36, 0.26, 0.16, 0.16, 0.16))

## a ladder-type cable tray along the face with a few cables laid in it and a bracket every 1.5 m
static func cable_tray(B, W: Wall, b: float, a0: float, a1: float) -> void:
	var tm := paint("tray", Color(0.74, 0.76, 0.78), 0.5, 0.6)
	var bk := paint("bracket", Color(0.18, 0.19, 0.21), 0.6, 0.6)
	var cm := paint("tray_cab", Color(0.1, 0.1, 0.12), 0.4, 0.2)
	var len_ := a1 - a0; var mid := (a0 + a1) * 0.5
	slab(B, W, "tray_rail", tm, mid, b + 0.15, len_, 0.05, 0.12, 0.1)
	slab(B, W, "tray_rail", tm, mid, b - 0.15, len_, 0.05, 0.12, 0.1)
	var x := a0 + 0.3
	while x < a1 - 0.1:
		slab(B, W, "tray_rung", tm, x, b, 0.04, 0.3, 0.05, 0.1)
		x += 0.4
	x = a0 + 0.5
	while x < a1 - 0.3:
		slab(B, W, "brk", bk, x, b, 0.1, 0.34, 0.1)
		x += 1.5
	for k in 3:
		slab(B, W, "tray_cab", cm, mid, b - 0.09 + k * 0.09, len_ - 0.1, 0.06, 0.06, 0.16)

## an insulator stack on a short arm: ceramic discs on a pin (a cross-arm insulator string stood on the face)
static func insulator(B, W: Wall, a: float, b: float, n := 4) -> void:
	var cm := paint("insul_c", Color(0.95, 0.92, 0.82), 0.4, 0.1)
	var br := paint("insul_pin", Color(0.2, 0.22, 0.24), 0.5, 0.5)
	slab(B, W, "insul_arm", br, a, b, 0.08, 0.08, 0.5, 0.02)
	for i in n:
		var c := 0.14 + i * 0.1
		B.add("insul_disc", ucyl(), cm, Transform3D(Basis(W.u * 0.4, W.n * 0.07, -Vector3.UP * 0.4), W.p(a, b, c)))

## a conduit run: pipe with clamps and small junction boxes along it
static func conduit(B, W: Wall, b: float, a0: float, a1: float) -> void:
	pipe_h(B, W, b, a0, a1, 0.05, paint("conduit", Color(0.92, 0.82, 0.5), 0.45, 0.4))
	var jm := paint("junction", Color(0.4, 0.44, 0.48), 0.5, 0.4)
	var x := a0 + (a1 - a0) * 0.3
	while x < a1 - 0.5:
		slab(B, W, "junction", jm, x, b, 0.2, 0.2, 0.12, 0.05)
		x += (a1 - a0) * 0.4

## a floodlight housing: dark lens in a hooded box on a bracket; no light, only a faint cold lens
static func floodlight(B, W: Wall, a: float, b: float) -> void:
	var hm := paint("flood_h", Color(0.3, 0.33, 0.36), 0.5, 0.5)
	var br := paint("pl_bracket", Color(0.2, 0.22, 0.24), 0.5, 0.5)
	slab(B, W, "flood_arm", br, a, b - 0.12, 0.06, 0.06, 0.5, 0.02)
	slab(B, W, "flood_box", hm, a, b, 0.7, 0.5, 0.3, 0.46)
	slab(B, W, "flood_hood", hm, a, b + 0.3, 0.76, 0.05, 0.4, 0.46)
	quad(B, W, "flood_lens", paint("flood_l", Color(0.16, 0.2, 0.24), 0.2, 0.3), a, b, 0.58, 0.38, 0.765)

## a canvas tarp lashed over a face: pleated sheet, hem and rope ties along the top.
## env402 (beta pass 52: the tarps read as flat pale cards): a darker weathered tone, folds that lean in and out in turn
## (so the sun picks out every other one), a sag between the ties, a ragged hem, a grimy lower band and dark creases.
static func tarp(B, W: Wall, a: float, b0: float, b1: float, ww: float, col: Color, seed_ := 0) -> void:
	var rr := RandomNumberGenerator.new(); rr.seed = seed_ + 71
	var cols := maxi(int(ww / 0.45), 4)
	var cw: float = ww / cols
	var worn := col.darkened(0.4).lerp(Color(0.3, 0.27, 0.22), 0.2)
	if T574.tarp(B, W, a, b0, b1, ww, paint("tarp_" + worn.to_html(false), worn, 0.97), paint("tarp_rope", Color(0.58, 0.5, 0.34), 0.9), seed_): return
	var grime := worn.darkened(0.35)
	var crease := paint("tarp_crease", Color(0.1, 0.09, 0.08), 0.95)
	for i in cols:
		var t := (float(i) + 0.5) / cols
		var aa := a + (t - 0.5) * ww
		var shade: float = [0.7, 1.0, 0.78, 1.06][i % 4]   # four steps only (each colour is one cached paint)
		var c := Color(worn.r * shade, worn.g * shade, worn.b * shade)
		var g := Color(grime.r * shade, grime.g * shade, grime.b * shade)
		var tie_f := fmod(float(i) + 0.5, 2.0) / 2.0          # ties every two folds: the cloth sags between them
		var top := b1 - 0.1 * sin(tie_f * PI) - 0.02
		var bot := b0 + rr.randf_range(0.0, 0.1) + (0.06 if i % 3 == 1 else 0.0)
		var h := top - bot
		var lean := -0.26 if i % 2 == 0 else 0.1         # negative kicks the fold's foot out from the face
		var rot := Basis(W.u, lean)
		var bs := rot * W.basis(cw * 1.04, 1.0, 0.04)
		var up := rot * Vector3.UP
		var T := W.p(aa, top, 0.1 + (0.03 if i % 2 == 0 else 0.0))    # the fold hangs from its top edge
		var main_h := h * 0.72
		var low_h := h - main_h
		B.add("tarp_" + c.to_html(false), K.ubox(), paint("tarp_" + c.to_html(false), c, 0.97), Transform3D(Basis(bs.x, bs.y * main_h, bs.z), T - up * (main_h * 0.5)))
		B.add("tarp_" + g.to_html(false), K.ubox(), paint("tarp_" + g.to_html(false), g, 0.97), Transform3D(Basis(bs.x, bs.y * low_h, bs.z), T - up * (main_h + low_h * 0.5)))
		if i > 0:
			slab(B, W, "tarp_crease", crease, aa - cw * 0.5, (b0 + top) * 0.5, 0.05, top - b0 - 0.08, 0.05, 0.08)
	var rp := paint("tarp_rope", Color(0.58, 0.5, 0.34), 0.9)
	slab(B, W, "tarp_rope", rp, a, b1 - 0.03, ww, 0.04, 0.12, 0.02)
	for i in range(0, cols + 1, 2):
		var aa := a + (float(i) / cols - 0.5) * ww
		slab(B, W, "tarp_tie", rp, aa, b1 - 0.12, 0.05, 0.2, 0.05, 0.1)

## a hanging vine: a thin stem with alternating leaves down its length (reads as a trailing strand, not a blob)
static func vine_drip(B, W: Wall, a: float, b0: float, b1: float, seed_ := 0) -> void:
	var rr := RandomNumberGenerator.new(); rr.seed = seed_ + 5
	var st := paint("vine_stem", Color(0.2, 0.34, 0.16), 0.9)
	slab(B, W, "vine_stem", st, a, (b0 + b1) * 0.5, 0.035, b1 - b0, 0.035, 0.05)
	var greens := [Color(0.2, 0.46, 0.2), Color(0.28, 0.56, 0.24), Color(0.36, 0.62, 0.28)]
	Leaf.note("vine", W.p(a, (b0 + b1) * 0.5), W.n)
	var y := b1 - 0.08
	var side := 1.0
	while y > b0:
		var g: Color = greens[rr.randi() % 3]
		var sz := rr.randf_range(0.13, 0.2)
		B.add("vine_leaf_" + g.to_html(false), Leaf.leaf(0 if side < 0.0 else 1) if Leaf.on() else ulow(), paint("ivy_" + g.to_html(false), g, 0.85), _t(W, a + side * 0.08, y, 0.09, sz * 1.3, sz, 0.05))
		side = -side
		y -= rr.randf_range(0.15, 0.24)
