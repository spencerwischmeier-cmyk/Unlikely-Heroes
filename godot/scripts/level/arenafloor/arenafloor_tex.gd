extends RefCounted
## arenafloor crack decal textures (procedural, cached). No game dependencies, so tools can load it alone.

static var _tex := {}

## dark cracks with a soft shadow halo and a thin pale chipped rim; star = radial impact, else one long run.
## Each layer is a max-coverage mask (so overlapping dabs don't pile up), composited halo -> rim -> core.
const TS := 320
const L244 := preload("res://scripts/level/load244/load244.gd")
const SRC244 := "res://scripts/level/arenafloor/arenafloor_tex.gd"

static func crack(v: int, star: bool) -> Texture2D:
	var key := "%d%s" % [v, "s" if star else ""]
	if _tex.has(key): return _tex[key]
	var S := TS
	var c244 := L244.image("arenafloor_crack_" + key, SRC244)   # load244: drawn on an earlier run (same seed, same pixels)
	if c244: _tex[key] = ImageTexture.create_from_image(c244); return _tex[key]
	var rng := RandomNumberGenerator.new(); rng.seed = 9100 + v * 31 + (7 if star else 0)
	var paths := []       # each: Array of [Vector2, width]
	var C := Vector2(S, S) * 0.5
	if star:
		for arm in 9:
			var a := TAU * arm / 9.0 + rng.randf_range(-0.2, 0.2)
			_walk(paths, rng, C + Vector2.from_angle(a) * 6.0, a, rng.randf_range(S * 0.3, S * 0.47), 6.0, true)
		var ring := []
		for k in 160:
			var a := TAU * k / 159.0
			ring.append([C + Vector2.from_angle(a) * (S * 0.1 + 2.5 * sin(a * 7.0) + rng.randf_range(-0.6, 0.6)), 2.8])
		paths.append(ring)
	else:
		_walk(paths, rng, Vector2(S * 0.06, S * 0.5 + rng.randf_range(-25, 25)), rng.randf_range(-0.2, 0.2), S * 0.9, 4.6, true)
	var halo := PackedFloat32Array(); halo.resize(S * S)
	var rim := PackedFloat32Array(); rim.resize(S * S)
	var core := PackedFloat32Array(); core.resize(S * S)
	for pth in paths:
		for q in pth:
			var p: Vector2 = q[0]; var w: float = q[1]
			_dab(halo, S, p, w * 2.8)
			_dab(rim, S, p + Vector2(0.7, -0.8), w * 1.3)
			_dab(core, S, p, w)
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var hc := Color(0.05, 0.04, 0.035); var rc := Color(0.7, 0.64, 0.56); var cc := Color(0.02, 0.018, 0.016)
	for y in S:
		for x in S:
			var i := y * S + x
			var ah := halo[i] * 0.5; var ar := rim[i] * 0.45; var ac := core[i] * 0.96
			if ah + ar + ac <= 0.0: img.set_pixel(x, y, Color(hc.r, hc.g, hc.b, 0.0)); continue
			var a := ah; var col := hc
			# over-composite rim then core
			var na := ar + a * (1.0 - ar)
			col = (rc * ar + col * a * (1.0 - ar)) / maxf(na, 1e-4); a = na
			na = ac + a * (1.0 - ac)
			col = (cc * ac + col * a * (1.0 - ac)) / maxf(na, 1e-4); a = na
			img.set_pixel(x, y, Color(col.r, col.g, col.b, a))
	img.generate_mipmaps()
	L244.store("arenafloor_crack_" + key, SRC244, img)
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t

static func _walk(paths: Array, rng: RandomNumberGenerator, p: Vector2, a: float, len_: float, w0: float, branch: bool) -> void:
	var pts := []
	var a0 := a
	var steps := int(len_ / 1.5)
	for s in steps:
		var k := 1.0 - float(s) / steps
		var a_kink := rng.randf_range(-0.5, 0.5) if rng.randf() < 0.06 else 0.0
		a = lerpf(a, a0, 0.08) + rng.randf_range(-0.14, 0.14) + a_kink
		p += Vector2.from_angle(a) * 1.5
		if p.x < 3 or p.y < 3 or p.x > TS - 4 or p.y > TS - 4: break
		pts.append([p, maxf(0.7, w0 * (0.35 + 0.65 * k) * rng.randf_range(0.8, 1.15))])
		if branch and rng.randf() < 0.03 and k > 0.2:
			var side := 1.0 if rng.randf() < 0.5 else -1.0
			_walk(paths, rng, p, a + side * rng.randf_range(0.5, 1.1), len_ * k * 0.45, w0 * k * 0.6, false)
	paths.append(pts)

## a soft round dab into a coverage mask (max)
static func _dab(m: PackedFloat32Array, S: int, p: Vector2, r: float) -> void:
	var r2 := r + 1.0
	for y in range(maxi(0, int(p.y - r2)), mini(S, int(p.y + r2) + 1)):
		for x in range(maxi(0, int(p.x - r2)), mini(S, int(p.x + r2) + 1)):
			var cv := clampf(r + 0.5 - Vector2(x + 0.5, y + 0.5).distance_to(p), 0.0, 1.0)
			var i := y * S + x
			if cv > m[i]: m[i] = cv
