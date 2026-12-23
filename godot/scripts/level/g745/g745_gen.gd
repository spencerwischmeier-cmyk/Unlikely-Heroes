extends SceneTree
## Makes textures/g745/*.png: look52's rings, soot, glowing cracks and rust runs and arenafloor's impact star, drawn finer.
##   godot --headless --path . -s res://scripts/level/g745/g745_gen.gd
## Each is the old formula with the old noise and seed, sampled finer, so a mark keeps its shape, size and strength; a fine noise
## chips the paint's edges. Prints the mean strength (alpha, or red for the additive cracks) of the old and the new.
const Tex := preload("res://scripts/level/arenafloor/arenafloor_tex.gd")
var DIR := "res://textures/g745/"
var Kit: GDScript      # loaded late: it needs the autoloads
var fine: FastNoiseLite

func _initialize() -> void:
	Kit = load("res://scripts/level/yard/look52_kit.gd")
	load("res://scripts/level/g745/g745.gd").ON = false      # the old pictures, to compare with
	fine = FastNoiseLite.new(); fine.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH; fine.seed = 745; fine.frequency = 0.5
	fine.fractal_type = FastNoiseLite.FRACTAL_FBM; fine.fractal_octaves = 3
	for r in [[34, 0.04, true, 22.4, 1024], [1, 0.035, false, 14.0, 1024], [22, 0.05, true, 16.4, 1024], [16, 0.16, true, 5.0, 512]]:
		_save("ring%d_%d_%s" % [r[0], int(r[1] * 100), r[2]], _ring(r[0], r[1], r[2], r[3], r[4]), Kit.ring_tex(r[0], r[1], r[2]))
	_save("soot", _soot(), Kit.soot_tex())
	for v in 3:
		_save("crack%d" % v, _crack(v), Kit.crack_tex(v), true)
		_save("streak%d" % v, _streak(v), Kit.streak_tex(v))
	_save("afc_star", _star(), Tex.crack(0, true))
	_save("chev", _chev(), Kit.chevron_tex())
	quit()

func _save(key: String, img: Image, old: Texture2D, red := false) -> void:
	img.save_png(DIR + key + ".png")
	print("%s %d -> %d px, mean %.4f -> %.4f" % [key, old.get_width(), img.get_width(), _mean(old.get_image(), red), _mean(img, red)])

func _mean(img: Image, red: bool) -> float:
	var s := 0.0
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			s += c.r if red else c.a
	return s / (img.get_width() * img.get_height())

## `size` = metres across, so the chips are the same size on every ring
func _ring(n: int, thick: float, dashed: bool, size: float, S: int) -> Image:
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8); img.fill(Color(1, 1, 1, 0))
	var k := 192.0 / S
	for y in S:
		for x in S:
			var p := Vector2((x + 0.5) / S - 0.5, (y + 0.5) / S - 0.5) * 2.0
			var r := p.length()
			if r >= 1.0 or r <= 1.0 - thick: continue
			var m := p * size * 0.5                              # metres from the middle
			var f := fine.get_noise_2d(m.x * 16.0, m.y * 16.0)
			var px := 2.0 / S                                    # one texel, in radii
			var edge := minf(1.0 - r, r - (1.0 - thick)) - thick * 0.08 + f * 0.03 / size
			var a := clampf(edge / px + 0.5, 0.0, 1.0)
			if dashed:
				var ang := fposmod(fposmod(atan2(p.y, p.x), TAU) / TAU * n, 1.0)
				var arc := minf(ang, 0.58 - ang) if ang < 0.79 else ang - 1.0      # to the nearer end of the dash
				a *= clampf((arc * TAU / n + f * 0.03 / size) / px + 0.5, 0.0, 1.0)
			a *= 0.7 + 0.3 * Kit._noise(x * k * 0.3, y * k * 0.3, 4)
			a *= 1.0 - 0.7 * smoothstep(0.26, 0.36, fine.get_noise_2d(m.x * 11.0 + 90.0, m.y * 11.0))      # worn flecks
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return img

## the painted double arrow: two bent bars, 1.5 to 1.7 m across on the floor
func _chev() -> Image:
	const S := 384
	const M := 1.6                                                   # metres across
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var px := (x + 0.5) / S - 0.5; var py := (y + 0.5) / S - 0.5
			var f := fine.get_noise_2d(px * M * 16.0, py * M * 16.0)
			var d := -1.0                                            # how far inside the paint, in picture widths
			for k in 2:
				var v := py - absf(px) * 0.9 - (k * 0.38 - 0.28)
				d = maxf(d, minf(minf(v, 0.17 - v) / 1.345, 0.48 - absf(px)))      # 1.345: the bar's slope
			var a := clampf((d + f * 0.015 / M) * S + 0.5, 0.0, 1.0)
			if a > 0.0:
				a *= 0.85 * (0.7 + 0.3 * Kit._noise(x * 0.0625, y * 0.0625, 6))
				a *= 1.0 - 0.7 * smoothstep(0.26, 0.36, fine.get_noise_2d(px * M * 11.0 + 90.0, py * M * 11.0))      # worn flecks
			img.set_pixel(x, y, Color(1, 1, 1, a))
	return img

func _soot() -> Image:
	var S := 512
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	for y in S:
		for x in S:
			var o := Vector2((x + 0.5) / 4.0 - 0.5, (y + 0.5) / 4.0 - 0.5)
			var p := Vector2((x + 0.5) / S - 0.5, (y + 0.5) / S - 0.5) * 2.0
			var f := fine.get_noise_2d(o.x * 0.6, o.y * 0.6)
			var a: float = clampf(1.0 - p.length() * (0.8 + 0.5 * Kit._noise(o.x * 0.09, o.y * 0.09, 12)), 0.0, 1.0)
			a = clampf(a + f * 0.14 * clampf(a * 5.0, 0.0, 1.0) * (1.0 - a), 0.0, 1.0)
			a = pow(a, 0.8) * (0.8 + 0.4 * Kit._noise(o.x * 0.3, o.y * 0.3, 14)) * (1.0 + f * 0.1)
			a *= clampf((1.0 - maxf(absf(p.x), absf(p.y))) * 8.0, 0.0, 1.0)      # (it ran into the quad's edge and was cut straight)
			img.set_pixel(x, y, Color(0.02, 0.018, 0.016, clampf(a * 0.9, 0.0, 0.88)))
	return img

func _streak(v: int) -> Image:
	var W := 192; var H := 384
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	for x in W:
		var ox := (x + 0.5) / 4.0 - 0.5
		for y in H:
			var oy := (y + 0.5) / 4.0 - 0.5
			var f := fine.get_noise_2d(ox * 1.6, oy * 0.08 + v * 40.0)      # fine runs, long and thin
			var s: float = clampf((Kit._noise(ox * 0.5, v * 9.1, 2) * 0.7 + Kit._noise(ox * 0.17, v * 3.3, 5) * 0.6 - 0.45 + f * 0.2) * 2.6, 0.0, 1.0)
			var t := clampf(oy / 96.0, 0.0, 1.0)
			var a: float = s * pow(1.0 - t, 1.5) * (0.75 + 0.25 * Kit._noise(ox * 0.8, oy * 0.2, 11)) * 0.8
			var c := Color(0.42, 0.2, 0.09).lerp(Color(0.25, 0.12, 0.07), t)
			img.set_pixel(x, y, Color(c.r, c.g, c.b, a))
	return img

## the same walk as Kit.crack_tex (same seed, same order of random numbers), drawn as tapering round strokes
func _crack(seed_: int) -> Image:
	const S := 128
	const Q := 4
	var N := S * Q
	var img := Image.create(N, N, false, Image.FORMAT_RGBA8); img.fill(Color(0, 0, 0, 1))
	var rng := RandomNumberGenerator.new(); rng.seed = 700 + seed_
	for arm in 7:
		var a := rng.randf() * TAU
		var p := Vector2(S * 0.5, S * 0.5) + Vector2.from_angle(a) * rng.randf_range(0, 8)
		var len_ := rng.randf_range(S * 0.18, S * 0.45)
		var step := 0
		while step < len_:
			a += rng.randf_range(-0.35, 0.35)
			var from := p
			p += Vector2.from_angle(a) * 1.5
			step += 1
			var k := 1.0 - float(step) / len_
			_stroke(img, from * Q, p * Q, (0.42 + 0.65 * k) * Q, Color(1.0, 0.45 + 0.3 * k, 0.1) * (0.4 + 0.9 * k))
			if rng.randf() < 0.06 and arm < 5:
				var a2 := a + rng.randf_range(0.6, 1.2) * (1.0 if rng.randf() < 0.5 else -1.0)
				var p2 := p
				for s2 in int(len_ * 0.3):
					a2 += rng.randf_range(-0.4, 0.4)
					var from2 := p2
					p2 += Vector2.from_angle(a2) * 1.5
					if p2.x < 0 or p2.y < 0 or p2.x >= S or p2.y >= S: break
					_stroke(img, from2 * Q, p2 * Q, 0.45 * Q, Color(0.9, 0.35, 0.08))
	return img

## a round-ended stroke, `r` px to each side: full in the middle, a dim glow at the rim; the brighter of old and new stays
func _stroke(img: Image, a: Vector2, b: Vector2, r: float, col: Color) -> void:
	var N := img.get_width(); var R := r + 1.5
	for y in range(maxi(0, int(minf(a.y, b.y) - R)), mini(N, int(maxf(a.y, b.y) + R) + 1)):
		for x in range(maxi(0, int(minf(a.x, b.x) - R)), mini(N, int(maxf(a.x, b.x) + R) + 1)):
			var q := Vector2(x + 0.5, y + 0.5)
			var d := q.distance_to(Geometry2D.get_closest_point_to_segment(q, a, b)) + fine.get_noise_2d(x * 0.4, y * 0.4) * 1.2
			var v := clampf(r - d + 0.5, 0.0, 1.0) * lerpf(1.0, 0.45, smoothstep(0.45, 1.0, d / r))
			if v <= 0.0: continue
			var o := img.get_pixel(x, y)
			img.set_pixel(x, y, Color(maxf(o.r, col.r * v), maxf(o.g, col.g * v), maxf(o.b, col.b * v), 1.0))

## arenafloor's impact star (Tex.crack(0, true)): the same paths, dabbed 3 times finer
func _star() -> Image:
	var T: int = Tex.TS
	const Q := 3
	var rng := RandomNumberGenerator.new(); rng.seed = 9100 + 7
	var paths := []
	var C := Vector2(T, T) * 0.5
	for arm in 9:
		var a := TAU * arm / 9.0 + rng.randf_range(-0.2, 0.2)
		Tex._walk(paths, rng, C + Vector2.from_angle(a) * 6.0, a, rng.randf_range(T * 0.3, T * 0.47), 6.0, true)
	var ring := []
	for k in 160:
		var a := TAU * k / 159.0
		ring.append([C + Vector2.from_angle(a) * (T * 0.1 + 2.5 * sin(a * 7.0) + rng.randf_range(-0.6, 0.6)), 2.8])
	paths.append(ring)
	return _afc(paths, Q)

## arenafloor's crack paths in its colours, `Q` times finer than Tex.TS
func _afc(paths: Array, Q: int) -> Image:
	var S: int = Tex.TS * Q
	var k := 0.165 / Q
	var masks := []
	for m in 3:
		var l := PackedFloat32Array(); l.resize(S * S); masks.append(l)
	for pth in paths:
		for i in pth.size():
			for half in (2 if i > 0 else 1):                  # one more dab between two, or the finer edge shows the beads
				var p: Vector2 = pth[i][0]; var w: float = pth[i][1]
				if half == 1: p = (p + pth[i - 1][0]) * 0.5; w = (w + pth[i - 1][1]) * 0.5
				_soft(masks[0], S, p * Q, w * Q, w * 3.9 * Q)
				Tex._dab(masks[1], S, (p + Vector2(0.7, -0.8)) * Q, w * 1.3 * Q)
				Tex._dab(masks[2], S, p * Q, w * Q)
	var img := Image.create(S, S, false, Image.FORMAT_RGBA8)
	var hc := Color(0.05, 0.04, 0.035); var rc := Color(0.7, 0.64, 0.56); var cc := Color(0.02, 0.018, 0.016)
	for y in S:
		for x in S:
			var i := y * S + x
			# the crack's edge is ragged: look the hard masks up a few pixels aside
			var j := clampi(y + roundi(fine.get_noise_2d(x * k, y * k) * Q * 7.0 / 3.0), 0, S - 1) * S + clampi(x + roundi(fine.get_noise_2d(x * k + 500.0, y * k) * Q * 7.0 / 3.0), 0, S - 1)
			var a: float = masks[0][i] * 0.5; var ar: float = masks[1][j] * 0.45; var ac: float = masks[2][j] * 0.96
			var col := hc
			var na := ar + a * (1.0 - ar)
			if na > 0.0: col = (rc * ar + col * a * (1.0 - ar)) / na
			a = na; na = ac + a * (1.0 - ac)
			if na > 0.0: col = (cc * ac + col * a * (1.0 - ac)) / na
			img.set_pixel(x, y, Color(col.r, col.g, col.b, na))
	return img

## the shadow round a crack: full up to r0, faded out at r1 (max). The old one was flat with a hard rim, which drawn finer looks like a sticker.
func _soft(m: PackedFloat32Array, S: int, p: Vector2, r0: float, r1: float) -> void:
	for y in range(maxi(0, int(p.y - r1)), mini(S, int(p.y + r1) + 1)):
		for x in range(maxi(0, int(p.x - r1)), mini(S, int(p.x + r1) + 1)):
			var cv := 1.0 - smoothstep(r0, r1, Vector2(x + 0.5, y + 0.5).distance_to(p))
			var i := y * S + x
			if cv > m[i]: m[i] = cv
