extends RefCounted
## plat173 textures: small seamless procedural top-surface sets (albedo, normal, optional emission) for the
## floating and moving platforms, built once per kind and shared. 256 px on PC, 128 px on phones.
## kinds: cargo (riveted worn steel), grate (open grating over a lit drop), perf (perforated plate), tread (diamond
## plate), planks_dock (tarred deck), planks_pallet (pallet slats), planks_drift (driftwood), scrap / hull (welded
## patchwork), stone (mossy cut stone), chevron (painted deck with direction chevrons), stripe (frame trim).
const Device := preload("res://scripts/device.gd")
const L244c := preload("res://scripts/level/load244/load244_plat.gd")
## texture repeat in metres per kind
const TILE := { cargo = 2.0, grate = 1.2, perf = 1.5, tread = 1.5, planks_dock = 2.0, planks_pallet = 2.2, planks_drift = 1.8,
	scrap = 2.4, hull = 2.4, stone = 2.0, chevron = 2.25, stripe = 1.0 }
static var _cache := {}
static var _gn: Image
static var _fn: Image
static var _s := 256

static func tex(kind: String) -> Dictionary:
	if _cache.has(kind): return _cache[kind]
	_s = 128 if Device.phone() else 256
	var f735: Dictionary = preload("res://scripts/level/o735/o735.gd").plat(kind)     # o735: the same pictures as files, compressed (PC)
	if not f735.is_empty(): _cache[kind] = f735; return f735
	var c244 := L244c.cached(kind, _s)   # load244: drawn on an earlier run (same recipe, same pixels)
	if not c244.is_empty(): _cache[kind] = c244; return c244
	if _gn == null:
		var a := FastNoiseLite.new(); a.seed = 71; a.frequency = 0.02; a.fractal_octaves = 3
		_gn = a.get_seamless_image(_s, _s, false, false, 0.15, true)
		var b := FastNoiseLite.new(); b.seed = 19; b.frequency = 0.09; b.fractal_octaves = 2
		_fn = b.get_seamless_image(_s, _s, false, false, 0.15, true)
		if _gn.get_width() != _s: _gn.resize(_s, _s); _fn.resize(_s, _s)
	var s := _s
	var al := Image.create(s, s, true, Image.FORMAT_RGB8)
	var hi := Image.create(s, s, false, Image.FORMAT_L8)
	var em: Image = null
	if kind == "grate" or kind == "perf": em = Image.create(s, s, true, Image.FORMAT_RGB8)
	for y in s:
		for x in s:
			var u := float(x) / s; var v := float(y) / s
			var g := _gn.get_pixel(x, y).r; var f := _fn.get_pixel(x, y).r
			var r := _px(kind, u, v, g, f)
			al.set_pixel(x, y, r[0]); hi.set_pixel(x, y, Color(r[1], r[1], r[1]))
			if em: em.set_pixel(x, y, r[2])
	al.generate_mipmaps()
	var bump := 1.6 if kind != "stripe" else 0.8
	hi.bump_map_to_normal_map(bump); hi.generate_mipmaps()
	if em: em.generate_mipmaps()
	var o := { a = ImageTexture.create_from_image(al), n = ImageTexture.create_from_image(hi) }
	if em: o["e"] = ImageTexture.create_from_image(em)
	_cache[kind] = o
	L244c.keep(kind, s, al, hi, em)
	return o

static func _h(a: float, b := 0.0) -> float:
	return fposmod(sin(a * 127.1 + b * 311.7) * 43758.5453, 1.0)

static func _ss(a: float, b: float, x: float) -> float:
	return smoothstep(a, b, x)

## one pixel: [albedo, height 0..1, emission]
static func _px(kind: String, u: float, v: float, g: float, f: float) -> Array:
	match kind:
		"cargo": return _cargo(u, v, g, f)
		"tread": return _tread(u, v, g, f)
		"grate": return _grate(u, v, g, f)
		"perf": return _perf(u, v, g, f)
		"planks_dock": return _planks(u, v, g, f, 5, 0.05, Color(0.5, 0.36, 0.24), Color(0.03, 0.03, 0.035), 0.5, true)
		"planks_pallet": return _planks(u, v, g, f, 5, 0.075, Color(0.74, 0.55, 0.34), Color(0.05, 0.035, 0.025), 0.25, false)
		"planks_drift": return _planks(u, v, g, f, 7, 0.03, Color(0.66, 0.63, 0.57), Color(0.12, 0.11, 0.1), 0.35, false)
		"scrap": return _scrap(u, v, g, f, false)
		"hull": return _scrap(u, v, g, f, true)
		"stone": return _stone(u, v, g, f)
		"chevron": return _chevron(u, v, g, f)
		_: return _stripe(u, v)

static func _cargo(u: float, v: float, g: float, f: float) -> Array:
	var cu := fposmod(u * 2.0, 1.0); var cv := fposmod(v * 2.0, 1.0)
	var d := minf(minf(cu, 1.0 - cu), minf(cv, 1.0 - cv))
	var steel := Color(0.58, 0.62, 0.66); var paint := Color(0.86, 0.58, 0.2)
	var col := paint * (0.86 + g * 0.3)
	var wear := _ss(0.62, 0.74, f * 0.7 + g * 0.5) * _ss(0.28, 0.02, d) + _ss(0.84, 0.92, f)
	col = col.lerp(steel * (0.8 + f * 0.3), clampf(wear, 0, 1))
	var h := 0.55
	# raised border bead on every plate and a dark seam between plates
	if d < 0.03: col *= 0.35; h = 0.1
	elif d < 0.07: col *= 1.12; h = 0.8
	# rivets
	for p in [[0.12, 0.12], [0.88, 0.12], [0.12, 0.88], [0.88, 0.88], [0.5, 0.1], [0.5, 0.9], [0.1, 0.5], [0.9, 0.5]]:
		var dd := Vector2(cu - p[0], cv - p[1]).length()
		if dd < 0.034: col = steel * (1.15 - dd * 8.0); h = 1.0
		elif dd < 0.05: col *= 0.55; h = 0.3
	return [col, h, Color.BLACK]

static func _tread(u: float, v: float, g: float, f: float) -> Array:
	var cu := fposmod(u * 2.0, 1.0); var cv := fposmod(v * 2.0, 1.0)
	var d := minf(minf(cu, 1.0 - cu), minf(cv, 1.0 - cv))
	var col := Color(0.4, 0.48, 0.56) * (0.85 + g * 0.3)
	var h := 0.4
	var sx := u * 12.0; var sy := v * 12.0
	var ix := int(floor(sx)); var iy := int(floor(sy))
	var px := fposmod(sx, 1.0) - 0.5; var py := fposmod(sy, 1.0) - 0.5
	var sg := 1.0 if (ix + iy) % 2 == 0 else -1.0
	var qx := (px + sg * py) * 0.7071; var qy := (px * -sg + py) * 0.7071
	var e := (qx * qx) / 0.2 + (qy * qy) / 0.012
	if e < 1.0:
		col *= 1.0 + (1.0 - e) * 0.22; h = 0.75 + (1.0 - e) * 0.25
	col = col.lerp(Color(0.26, 0.3, 0.36), _ss(0.8, 0.95, f) * 0.5)
	if d < 0.025: col *= 0.4; h = 0.1
	return [col, h, Color.BLACK]

static func _grate(u: float, v: float, g: float, f: float) -> Array:
	# bearing bars along x (pitch 1/6, 40% wide), cross rods along y (pitch 1/3)
	var bu := fposmod(v * 6.0, 1.0)   # across the bars
	var rod := fposmod(u * 3.0, 1.0)
	var bar := 1.0 if absf(bu - 0.5) < 0.19 else 0.0
	var cross := 1.0 if absf(rod - 0.5) < 0.07 else 0.0
	var solid := maxf(bar, cross)
	var dist := minf(absf(absf(bu - 0.5) - 0.19), absf(absf(rod - 0.5) - 0.07) * 2.0)
	if solid > 0.5:
		var col := Color(0.4, 0.44, 0.5) * (0.8 + g * 0.35)
		col = col.lerp(Color(0.5, 0.33, 0.2), _ss(0.7, 0.9, f) * 0.5)   # a little rust
		var edge := absf(bu - 0.5) / 0.19
		return [col * (0.85 + (1.0 - edge) * 0.2), 0.9, Color.BLACK]
	var glow := _ss(0.0, 0.16, dist)
	return [Color(0.03, 0.05, 0.07), 0.0, Color(0.1, 0.75, 0.9) * (0.15 + glow * 0.85)]

static func _perf(u: float, v: float, g: float, f: float) -> Array:
	var cu := fposmod(u * 4.0, 1.0) - 0.5; var cv := fposmod(v * 4.0, 1.0) - 0.5
	var dd := Vector2(cu, cv).length()
	if dd < 0.3:
		return [Color(0.03, 0.06, 0.09), 0.0, Color(0.1, 0.7, 0.85) * (0.15 + 0.85 * _ss(0.3, 0.06, dd))]
	var col := Color(0.34, 0.44, 0.52) * (0.85 + g * 0.3)
	col = col.lerp(Color(0.2, 0.26, 0.32), _ss(0.75, 0.92, f) * 0.6)
	var h := 0.55 + _ss(0.42, 0.3, dd) * 0.35
	if dd < 0.34: col *= 1.35
	return [col, h, Color.BLACK]

static func _planks(u: float, v: float, g: float, f: float, n: int, gap: float, tint: Color, gapcol: Color, wear: float, tar: bool) -> Array:
	var row := int(floor(v * n)); var rv := v * n - row
	var j := _h(float(row), 3.0)
	var uu := fposmod(u - j, 1.0)
	var half := 0.5
	var seg := int(floor(uu / half))
	var su := fposmod(uu, half) / half     # 0..1 along the plank
	if rv < gap:
		return [gapcol, 0.0 if not tar else 0.12, Color.BLACK]
	if su < 0.012 or su > 0.988:
		return [gapcol * 1.2, 0.05, Color.BLACK]
	var id := _h(float(row) * 7.0 + float(seg), 9.0)
	var col := tint * (0.78 + id * 0.34)
	var grain := 0.5 + 0.5 * sin((rv * 14.0 + g * 5.0 + id * 9.0) * PI)
	col *= 0.9 + grain * 0.16
	col = col.lerp(col * 0.55, _ss(0.66, 0.9, f) * wear)
	col = col.lerp(Color(0.72, 0.7, 0.62), _ss(0.8, 0.95, g) * wear * 0.6)
	var h := 0.7 + grain * 0.1
	if rv < gap + 0.04 or rv > 0.96: h = 0.55; col *= 0.85
	# tar seam: bleeds into the plank edge
	if tar and (rv < gap + 0.09): col = col.lerp(gapcol, 0.45)
	# nails near each plank end
	for q in [0.07, 0.93]:
		for rr in [0.28, 0.72]:
			var dd := Vector2((su - q) * half * 1.7, (rv - rr) * 0.5).length()
			if dd < 0.022: col = Color(0.2, 0.2, 0.22) * (1.2 - dd * 20.0); h = 0.95
	return [col, h, Color.BLACK]

static func _scrap(u: float, v: float, g: float, f: float, hull: bool) -> Array:
	var base := Color(0.56, 0.33, 0.18) if not hull else Color(0.32, 0.38, 0.43)
	var dark := Color(0.34, 0.2, 0.12) if not hull else Color(0.2, 0.25, 0.3)
	var col := base.lerp(dark, _ss(0.3, 0.75, g)) * (0.88 + f * 0.25)
	if hull: col = col.lerp(Color(0.5, 0.3, 0.17), _ss(0.74, 0.92, f) * 0.6)    # rust bleeding through
	var h := 0.45
	# welded patches
	var patches := [[0.04, 0.06, 0.5, 0.46], [0.56, 0.08, 0.96, 0.5], [0.08, 0.54, 0.46, 0.94], [0.52, 0.58, 0.94, 0.92]]
	var tints: Array = [Color(0.34, 0.5, 0.52), Color(0.78, 0.62, 0.24), Color(0.5, 0.52, 0.58), Color(0.42, 0.55, 0.38)] if not hull else \
		[Color(0.84, 0.62, 0.18), Color(0.58, 0.62, 0.66), Color(0.3, 0.46, 0.56), Color(0.7, 0.32, 0.22)]
	for i in 4:
		var p: Array = patches[i]
		if u > p[0] and u < p[2] and v > p[1] and v < p[3]:
			var dx := minf(u - p[0], p[2] - u); var dy := minf(v - p[1], p[3] - v)
			var d := minf(dx, dy)
			var pc: Color = tints[i] * (0.82 + g * 0.3)
			pc = pc.lerp(Color(0.3, 0.2, 0.14), _ss(0.78, 0.94, f) * 0.55)
			col = pc; h = 0.62
			if d < 0.014: col = Color(0.78, 0.7, 0.52) * (0.9 + f * 0.2); h = 0.9
			elif d < 0.03: h = 0.35; col *= 0.7
			for cx in [p[0] + 0.05, p[2] - 0.05]:
				for cy in [p[1] + 0.05, p[3] - 0.05]:
					var bd := Vector2(u - cx, v - cy).length()
					if bd < 0.017: col = Color(0.55, 0.52, 0.5) * (1.2 - bd * 14.0); h = 1.0
	return [col, h, Color.BLACK]

static func _stone(u: float, v: float, g: float, f: float) -> Array:
	var rows := 3
	var row := int(floor(v * rows)); var rv := v * rows - row
	var off := 0.25 * (row % 2) + _h(float(row), 5.0) * 0.1
	var uu := fposmod(u * 2.0 + off * 2.0, 2.0)
	var col_i := int(floor(uu)); var cu := uu - col_i
	var d := minf(minf(cu, 1.0 - cu) * 0.5, minf(rv, 1.0 - rv) * 0.33)   # rough metric distance in tile units
	var id := _h(float(row) * 3.0 + float(col_i), 1.0)
	var stone := Color(0.7, 0.64, 0.52).lerp(Color(0.58, 0.62, 0.58), id * 0.7) * (0.9 + f * 0.18)
	var grout := Color(0.3, 0.3, 0.27)
	var moss := Color(0.36, 0.56, 0.24)
	var h := _ss(0.0, 0.035, d) * 0.7 + 0.1
	var col := stone
	var gm := _ss(0.045, 0.012, d)
	col = col.lerp(grout, gm)
	var mm := clampf(_ss(0.45, 0.8, g) * 0.8 + _ss(0.07, 0.0, d) * 0.9 * _ss(0.3, 0.6, g + f * 0.4), 0, 1)
	col = col.lerp(moss * (0.7 + f * 0.3), mm * 0.6)
	return [col, h, Color.BLACK]

static func _chevron(u: float, v: float, g: float, f: float) -> Array:
	var base := Color(0.55, 0.64, 0.72) * (0.9 + g * 0.2)
	var h := 0.5
	var cu := fposmod(u * 2.0, 1.0)
	# chevrons: V bands, point towards -v
	var t := fposmod(v * 2.0 + absf(cu - 0.5) * 0.9, 1.0)
	var band := _ss(0.0, 0.03, t) * _ss(0.5, 0.47, t)
	var col := base
	if band > 0.01:
		var worn := _ss(0.82, 0.95, f) * 0.7
		col = base.lerp(Color(0.04, 0.55, 0.8) * (0.9 + g * 0.2), band * (1.0 - worn))
		h = 0.38
	# plate seams every half tile and rivets
	var su := fposmod(u * 2.0, 1.0); var sv := fposmod(v * 2.0, 1.0)
	var sd := minf(minf(su, 1.0 - su), minf(sv, 1.0 - sv))
	if sd < 0.012: col *= 0.55; h = 0.2
	var rd := Vector2(su - 0.5, sv - 0.5).length()
	if rd > 0.43 and rd < 0.47 and fposmod(atan2(sv - 0.5, su - 0.5) * 8.0 / TAU, 1.0) < 0.3: col = Color(0.55, 0.6, 0.65); h = 0.9
	col = col.lerp(Color(0.5, 0.55, 0.6), _ss(0.9, 0.97, f) * 0.5)
	return [col, h, Color.BLACK]

static func _stripe(u: float, v: float) -> Array:
	var t := fposmod((u + v) * 2.0, 1.0)
	var on := t < 0.5
	return [Color(1, 1, 1) if on else Color(0.1, 0.1, 0.1), 0.7 if on else 0.4, Color.BLACK]
