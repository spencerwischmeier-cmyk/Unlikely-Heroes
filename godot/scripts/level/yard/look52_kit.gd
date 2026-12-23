extends RefCounted
## look52 kit (helpers, batching, procedural textures) for row_look52.gd and arena_look52.gd. look52: Container Row and the Crane Bot arena get a proper look (late file areas/y_yard_row52.gd, final coords).
## Visual only: nothing here has a collider, nothing stands in a lane the fights use, no gameplay script is touched.
##
## Container Row
##   - every container in the Row gets varied dressing: a faded invented logo (shapes only, no text, no real
##     brands), a shipping-line colour band, rust streaks, and every third or so stands open: dark interior,
##     cargo crates in the opening, both door leaves swung flat against the sides
##   - the gantry gets knee braces, ladders, hazard feet, a sagging cable festoon with bulbs under each girder
##   - glossy puddles, painted fight-ring and exit chevrons on the floor, a pair of work-light lamps
## Crane Bot arena
##   - a stage backdrop behind the boss's drop point: a furnace glow disc, two gear halos and a proscenium arch
##     on hazard pylons, hung with chains
##   - crane rigging: cable festoons along the runways, junction boxes with cable drops, a parked sling, a cab
##     with a window and cable reels on the moving bridge
##   - scorch scars with glowing cracks, wall soot, readable floor markings (dashed danger ring, corner
##     brackets round the cover blocks, entry chevrons) and a warm back-light with a cool fill
##   --no-look52   leave the Row and the arena as they were
## Everything is batched into MultiMeshes (one draw per material); no instance uniforms; four omni lights.

const K := preload("res://scripts/level/yard/yard_kit.gd")
const G745 := preload("res://scripts/level/g745/g745.gd")   # the marks below, sharp (PC)

# ------------------------------------------------------------------ batching
class Batch:
	var mats := {}      # key -> Material
	var meshes := {}    # key -> Mesh
	var xfs := {}       # key -> Array[Transform3D]
	func add(key: String, mesh: Mesh, mat: Material, xf: Transform3D) -> void:
		if not xfs.has(key): xfs[key] = []; mats[key] = mat; meshes[key] = mesh
		xfs[key].append(xf)
	func flush(host: Node3D, shadows := false, vis_end := 120.0) -> int:
		var n := 0
		for k in xfs:
			var a: Array = xfs[k]
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = meshes[k]; mm.instance_count = a.size()
			for i in a.size(): mm.set_instance_transform(i, a[i])
			var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.material_override = mats[k]
			mi.name = "L52_" + k.replace("|", "_")
			mi.set_meta("xforms", a)   # water351 reads the puddles back (the dummy renderer can't)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = vis_end; mi.visibility_range_end_margin = 8.0
			preload("res://scripts/level/g875/g875.gd").mark(mi, mats[k])
			host.add_child(mi)
			n += a.size()
		xfs.clear()
		return n

static var _cache := {}
static var _unit_box: BoxMesh
static var _unit_quad: QuadMesh

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-look52")

static func ubox() -> BoxMesh:
	if _unit_box == null: _unit_box = BoxMesh.new(); _unit_box.size = Vector3.ONE
	return _unit_box

static func uquad() -> QuadMesh:
	if _unit_quad == null: _unit_quad = QuadMesh.new(); _unit_quad.size = Vector2.ONE
	return _unit_quad

static func tf(pos: Vector3, size: Vector3, yaw := 0.0, pitch := 0.0, roll := 0.0) -> Transform3D:
	var b := Basis.from_euler(Vector3(pitch, yaw, roll)) * Basis.from_scale(size)
	return Transform3D(b, pos)

## a box beam from a to b with a square section w
static func beam_tf(a: Vector3, b: Vector3, w: float) -> Transform3D:
	var d := b - a
	var up := Vector3.UP if absf(d.normalized().y) < 0.99 else Vector3.RIGHT
	return Transform3D(Basis.looking_at(d, up) * Basis.from_scale(Vector3(w, w, d.length())), (a + b) * 0.5)

## a quad lying on a vertical face with outward normal n (horizontal), `w` along the face, `h` tall
static func face_tf(pos: Vector3, n: Vector3, w: float, h: float, roll := 0.0) -> Transform3D:
	var b := Basis(Vector3.UP, atan2(n.x, n.z)) * Basis(Vector3(0, 0, 1), roll) * Basis.from_scale(Vector3(w, h, 1))
	return Transform3D(b, pos)

## a quad lying flat on the floor, `yaw` about the vertical axis
static func floor_tf(pos: Vector3, w: float, d: float, yaw := 0.0) -> Transform3D:
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -PI / 2) * Basis.from_scale(Vector3(w, d, 1))
	return Transform3D(b, pos)

# ------------------------------------------------------------------ procedural textures (small, cached)
static func _hash(x: int, y: int, s: int) -> float:
	var h := (x * 374761393 + y * 668265263 + s * 2147483647) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h & 0xffff) / 65535.0

static func _noise(x: float, y: float, s: int) -> float:
	var xi := floori(x); var yi := floori(y)
	var fx := x - xi; var fy := y - yi
	fx = fx * fx * (3.0 - 2.0 * fx); fy = fy * fy * (3.0 - 2.0 * fy)
	var a := lerpf(_hash(xi, yi, s), _hash(xi + 1, yi, s), fx)
	var b := lerpf(_hash(xi, yi + 1, s), _hash(xi + 1, yi + 1, s), fx)
	return lerpf(a, b, fy)

## invented container-line marks: 0 wave in a disc, 1 triple chevron, 2 diamond and bar, 3 ring and slash,
## 4 stacked bars and dot. Faded and chipped, white on alpha.
static func logo_tex(kind: int) -> Texture2D:
	var key := "logo%d" % kind
	if _cache.has(key): return _cache[key]
	var W := 128; var H := 64
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	for y in H:
		for x in W:
			var p := Vector2((x - W * 0.5) / (H * 0.5), (y - H * 0.5) / (H * 0.5))   # x spans +-2, y +-1
			var on_ := false
			match kind:
				0:
					var d := Vector2(p.x + 0.9, p.y).length()
					on_ = d < 0.85 and (d > 0.62 or absf(fposmod(p.x * 5.0 + sin(p.y * 6.0) * 0.8, 1.0) - 0.5) < 0.2) or (p.x > 0.2 and p.x < 1.7 and absf(p.y) < 0.12) or (p.x > 0.2 and p.x < 1.2 and absf(p.y - 0.4) < 0.1)
				1:
					for k in 3:
						var cx := -1.2 + k * 0.75
						var v := absf(p.y) * 0.9 - (p.x - cx)
						if v > -0.25 and v < 0.0 and p.x < cx + 0.2 + 0.0 and absf(p.y) < 0.8: on_ = true
					if p.x > 1.1 and p.x < 1.8 and absf(p.y) < 0.55 and absf(p.y) > 0.3: on_ = true
				2:
					on_ = (absf(p.x + 1.0) + absf(p.y)) < 0.8 and (absf(p.x + 1.0) + absf(p.y)) > 0.45 or (p.x > -0.1 and p.x < 1.8 and absf(p.y) < 0.2) or ((absf(p.x + 1.0) + absf(p.y)) < 0.2)
				3:
					var d3 := Vector2(p.x + 0.9, p.y).length()
					on_ = (d3 < 0.85 and d3 > 0.6) or absf((p.x + 0.9) - p.y * 0.9) < 0.1 and d3 < 0.7 or (p.x > 0.2 and p.x < 1.8 and absf(p.y + 0.35) < 0.1) or (p.x > 0.2 and p.x < 1.4 and absf(p.y - 0.25) < 0.1)
				_:
					on_ = (p.x > -1.7 and p.x < 0.2 and (absf(p.y + 0.55) < 0.14 or absf(p.y) < 0.14 or absf(p.y - 0.55) < 0.14)) or (Vector2(p.x - 1.0, p.y).length() < 0.6 and Vector2(p.x - 1.0, p.y).length() > 0.4)
			var a := 0.0
			if on_:
				var wear := _noise(x * 0.35, y * 0.35, kind + 3)
				a = clampf(0.9 - maxf(0.0, wear - 0.45) * 2.6, 0.0, 0.9)
				if _hash(x, y, 7) < 0.1: a *= 0.5
			img.set_pixel(x, y, Color(1, 1, 1, a))
	img.generate_mipmaps()   # look99: without mips these shimmer at range
	var t := ImageTexture.create_from_image(img)
	_cache[key] = t
	return t

## vertical rust runs: thin dark-orange streaks fading downwards
static func streak_tex(variant: int) -> Texture2D:
	var key := "streak%d" % variant
	if _cache.has(key): return _cache[key]
	var hd := G745.tex(key)
	if hd: _cache[key] = hd; return hd
	var W := 48; var H := 96
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	for x in W:
		var col := _noise(x * 0.5, variant * 9.1, 2)
		var col2 := _noise(x * 0.17, variant * 3.3, 5)
		var strength := clampf((col * 0.7 + col2 * 0.6 - 0.45) * 2.6, 0.0, 1.0)
		for y in H:
			var t_ := float(y) / H
			var fade := pow(1.0 - t_, 1.5) * (0.75 + 0.25 * _noise(x * 0.8, y * 0.2, 11))
			var a := strength * fade * 0.8
			var c := Color(0.42, 0.2, 0.09).lerp(Color(0.25, 0.12, 0.07), t_)
			img.set_pixel(x, y, Color(c.r, c.g, c.b, a))
	img.generate_mipmaps()   # look99: without mips these shimmer at range
	var t := ImageTexture.create_from_image(img)
	_cache[key] = t
	return t

## a dashed ring (a quad's worth): `n` dashes, thickness as a fraction of the radius
static func ring_tex(n: int, thick: float, dashed := true) -> Texture2D:
	var key := "ring%d_%d_%s" % [n, int(thick * 100), dashed]
	if _cache.has(key): return _cache[key]
	var hd := G745.tex(key)
	if hd: _cache[key] = hd; return hd
	var S := 192
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var p := Vector2((x + 0.5) / S - 0.5, (y + 0.5) / S - 0.5) * 2.0
			var r := p.length()
			var a := 0.0
			if r < 1.0 and r > 1.0 - thick:
				var edge := minf((1.0 - r), (r - (1.0 - thick))) / thick
				a = clampf(edge * 5.0, 0.0, 1.0)
				if dashed:
					var ang := fposmod(atan2(p.y, p.x), TAU) / TAU * n
					if fposmod(ang, 1.0) > 0.58: a = 0.0
				a *= 0.7 + 0.3 * _noise(x * 0.3, y * 0.3, 4)
				if _hash(x, y, 9) < 0.05: a *= 0.3
			img.set_pixel(x, y, Color(1, 1, 1, a))
	img.generate_mipmaps()   # look99: without mips these shimmer at range
	var t := ImageTexture.create_from_image(img)
	_cache[key] = t
	return t

## a painted chevron arrow (points to +Y of the texture, which the floor quad maps to -Z before yaw)
static func chevron_tex() -> Texture2D:
	if _cache.has("chev"): return _cache["chev"]
	var hd := G745.tex("chev") if G745.G814 else null
	if hd: _cache["chev"] = hd; return hd
	var S := 96
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var px := (x + 0.5) / S - 0.5; var py := (y + 0.5) / S - 0.5
			var on_ := false
			for k in 2:
				var v := py - absf(px) * 0.9 - (k * 0.38 - 0.28)   # chevron k: point up
				on_ = on_ or (v > -0.0 and v < 0.17 and absf(px) < 0.48)
			var a := 0.0
			if on_: a = 0.85 * (0.7 + 0.3 * _noise(x * 0.25, y * 0.25, 6)) * (0.35 if _hash(x, y, 2) < 0.07 else 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a))
	img.generate_mipmaps()   # look99: without mips these shimmer at range
	var t := ImageTexture.create_from_image(img)
	_cache["chev"] = t
	return t

## soot blotch with an irregular edge
static func soot_tex() -> Texture2D:
	if _cache.has("soot"): return _cache["soot"]
	var hd := G745.tex("soot")
	if hd: _cache["soot"] = hd; return hd
	var S := 128
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var p := Vector2((x + 0.5) / S - 0.5, (y + 0.5) / S - 0.5) * 2.0
			var r := p.length() * (0.8 + 0.5 * _noise(x * 0.09, y * 0.09, 12))
			var a := clampf(1.0 - r, 0.0, 1.0)
			a = pow(a, 0.8) * (0.8 + 0.4 * _noise(x * 0.3, y * 0.3, 14))
			img.set_pixel(x, y, Color(0.02, 0.018, 0.016, clampf(a * 0.9, 0.0, 0.88)))
	img.generate_mipmaps()   # look99: without mips these shimmer at range
	var t := ImageTexture.create_from_image(img)
	_cache["soot"] = t
	return t

## cracked slag glowing in the scorch: a few branching bright lines on black (used additively)
static func crack_tex(seed_: int) -> Texture2D:
	var key := "crack%d" % seed_
	if _cache.has(key): return _cache[key]
	var hd := G745.tex(key)
	if hd: _cache[key] = hd; return hd
	var S := 128
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 1))
	var rng := RandomNumberGenerator.new(); rng.seed = 700 + seed_
	for arm in 7:
		var a := rng.randf() * TAU
		var p := Vector2(S * 0.5, S * 0.5) + Vector2.from_angle(a) * rng.randf_range(0, 8)
		var len_ := rng.randf_range(S * 0.18, S * 0.45)
		var step := 0
		while step < len_:
			a += rng.randf_range(-0.35, 0.35)
			p += Vector2.from_angle(a) * 1.5
			step += 1
			var k := 1.0 - float(step) / len_
			for o in [Vector2.ZERO, Vector2(1, 0), Vector2(0, 1)]:
				var q: Vector2 = p + o
				if q.x < 0 or q.y < 0 or q.x >= S or q.y >= S: continue
				var col := Color(1.0, 0.45 + 0.3 * k, 0.1, 1.0) * (0.4 + 0.9 * k * (1.0 if o == Vector2.ZERO else 0.45))
				var old := img.get_pixelv(q)
				img.set_pixelv(q, Color(maxf(old.r, col.r), maxf(old.g, col.g), maxf(old.b, col.b), 1.0))
			if rng.randf() < 0.06 and arm < 5:
				var a2 := a + rng.randf_range(0.6, 1.2) * (1.0 if rng.randf() < 0.5 else -1.0)
				var p2 := p
				for s2 in int(len_ * 0.3):
					a2 += rng.randf_range(-0.4, 0.4); p2 += Vector2.from_angle(a2) * 1.5
					if p2.x < 0 or p2.y < 0 or p2.x >= S or p2.y >= S: break
					img.set_pixelv(p2, Color(0.9, 0.35, 0.08, 1))
	img.generate_mipmaps()   # look99: without mips these shimmer at range
	var t := ImageTexture.create_from_image(img)
	_cache[key] = t
	return t

## a glossy irregular puddle outline as a triangle-fan mesh (flat, y = 0)
static func puddle_mesh(variant: int) -> ArrayMesh:
	var key := "pud%d" % variant
	if _cache.has(key): return _cache[key]
	var n := 22
	var rng := RandomNumberGenerator.new(); rng.seed = 40 + variant
	var verts := PackedVector3Array(); var norms := PackedVector3Array(); var uvs := PackedVector2Array()
	verts.append(Vector3.ZERO); norms.append(Vector3.UP); uvs.append(Vector2(0.5, 0.5))
	var rr := []
	for i in n: rr.append(1.0 + 0.28 * sin(i * 2.1 + variant) + rng.randf_range(-0.12, 0.12))
	for i in n:
		var a := TAU * i / n
		var p := Vector3(cos(a) * rr[i], 0, sin(a) * rr[i] * 0.7)
		verts.append(p); norms.append(Vector3.UP); uvs.append(Vector2(0.5 + cos(a) * 0.5, 0.5 + sin(a) * 0.5))
	var idx := PackedInt32Array()
	for i in n:
		idx.append(0); idx.append(1 + (i + 1) % n); idx.append(1 + i)
	var arr := []; arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts; arr[Mesh.ARRAY_NORMAL] = norms; arr[Mesh.ARRAY_TEX_UV] = uvs; arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_cache[key] = m
	return m

# ------------------------------------------------------------------ materials (cached)
static func decal_mat(key: String, tex: Texture2D, col: Color, additive := false, rough := 0.92) -> StandardMaterial3D:
	var k := "dm|" + key
	if _cache.has(k): return _cache[k]
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex; m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = rough; m.metallic = 0.0; m.metallic_specular = 0.2
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.shadow_to_opacity = false
	m.render_priority = 2
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if additive:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.render_priority = 3
	_cache[k] = m
	return m

static func flat_mat(key: String, col: Color, rough := 0.8, metal := 0.0, alpha := false, emit := 0.0) -> StandardMaterial3D:
	var k := "fm|" + key
	if _cache.has(k): return _cache[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = col; m.roughness = rough; m.metallic = metal
	if alpha:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.render_priority = 2
	if emit > 0.0:
		m.emission_enabled = true; m.emission = Color(col.r, col.g, col.b); m.emission_energy_multiplier = emit
	_cache[k] = m
	return m

static func puddle_mat() -> StandardMaterial3D:
	if _cache.has("puddle"): return _cache["puddle"]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.03, 0.045, 0.06, 0.82)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.03; m.metallic = 0.15; m.metallic_specular = 1.0
	m.emission_enabled = true; m.emission = Color(0.1, 0.14, 0.2); m.emission_energy_multiplier = 0.35
	m.render_priority = 2
	_cache["puddle"] = m
	return m

# ------------------------------------------------------------------ shared helpers
## all container-sized boxes in a rect: [{c: Vector3 centre, s: Vector3 size, yaw0: bool long along x}]
static func find_containers(L: Node3D, area: Rect2) -> Array:
	var out := []
	for gi in L.find_children("*", "MeshInstance3D", true, false):
		var g := gi as MeshInstance3D
		var sz := Vector3.ZERO
		if g.mesh is BoxMesh: sz = (g.mesh as BoxMesh).size
		elif g.mesh == null:
			for ch in g.get_children():
				if ch is StaticBody3D:
					for cs in ch.get_children():
						if cs is CollisionShape3D and (cs as CollisionShape3D).shape is BoxShape3D: sz = ((cs as CollisionShape3D).shape as BoxShape3D).size
		if sz == Vector3.ZERO: continue
		var long_ := maxf(sz.x, sz.z); var short_ := minf(sz.x, sz.z)
		if absf(long_ - 5.0) > 0.05 or absf(short_ - 2.4) > 0.05 or sz.y < 2.0 or sz.y > 2.6: continue
		var gp := g.global_position
		if not area.has_point(Vector2(gp.x, gp.z)): continue
		out.append({ c = gp, s = sz, tint = _tint_of(g) })
	return out

static func _tint_of(g: MeshInstance3D) -> Color:
	for mi in g.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).get_surface_override_material(0)
		if m is StandardMaterial3D: return (m as StandardMaterial3D).albedo_color
	if g.material_override is StandardMaterial3D: return (g.material_override as StandardMaterial3D).albedo_color
	return Color(0.6, 0.4, 0.3)

static func inside_any(boxes: Array, p: Vector3, grow := 0.0) -> bool:
	for b in boxes:
		var c: Vector3 = b.c; var s: Vector3 = b.s
		if absf(p.x - c.x) < s.x * 0.5 + grow and absf(p.z - c.z) < s.z * 0.5 + grow and p.y > c.y - 0.1 and p.y < c.y + s.y + 0.1: return true
	return false

## a sagging cable from a to b (nsegs segments), optionally with bulbs; adds into batch B
static func festoon(B: Batch, a: Vector3, b: Vector3, sag: float, w: float, bulbs_every := 0.0, segs := 10) -> void:
	var prev := a
	var cable_m: Material = K.mat("cable")
	var glow_m: Material = K.mat("glow_white")
	var d := (b - a).length()
	var nb := 0.0
	for i in range(1, segs + 1):
		var t_ := float(i) / segs
		var p := a.lerp(b, t_) - Vector3(0, sag * 4.0 * t_ * (1.0 - t_), 0)
		B.add("cable", ubox(), cable_m, beam_tf(prev, p, w))
		if bulbs_every > 0.0:
			nb += d / segs
			if nb >= bulbs_every and i < segs:
				nb = 0.0
				B.add("bulb", ubox(), glow_m, tf(p - Vector3(0, 0.16, 0), Vector3(0.2, 0.26, 0.2)))
				B.add("cable", ubox(), cable_m, tf(p - Vector3(0, 0.05, 0), Vector3(0.04, 0.12, 0.04)))
		prev = p

