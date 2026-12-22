extends RefCounted
## eye509 (`--no-eye509` leaves it out; PC only): the glowing eyes and hat lamps enemy.add_eye makes were coarse balls
## of one flat, blown-out colour. Each now reads as a lamp behind a lens: a bright core, a bladed iris and a rim. It is a
## picture multiplied into the eye's own glow, so colour, energy, blinking, the squint, the white hit flash and every
## warning flare work as before. Same size and place. Bots only: Dodger's eyes are not made here.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-eye509") and preload("res://scripts/device.gd").tier() == "pc"
const N := 256
static var _tex: ImageTexture
static var _bar: ImageTexture

## `m` and `sm` are the new eye's own material and ball (facing +Z).
static func lens(m: StandardMaterial3D, sm: SphereMesh) -> void:
	if not ON: return
	sm.radial_segments = 32; sm.rings = 16
	if _tex == null: _tex = _make()
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	m.emission_texture = _tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

## Drawn once: the ball's own mapping, so rings stay round. The front (+Z) is on the seam, half way down.
static func _make() -> ImageTexture:
	var data := PackedByteArray(); data.resize(N * 2 * N)
	for y in N:
		var v := (y + 0.5) / N * PI
		var sv := sin(v); var dy := cos(v)
		for x in N * 2:
			var u := (x + 0.5) / (N * 2) * TAU
			var dx := sin(u) * sv
			var r := sqrt(dx * dx + dy * dy) if cos(u) > 0.0 else 1.0
			var k := 1.0 - smoothstep(0.26, 0.31, r)                                              # the lamp
			var iris := smoothstep(0.36, 0.41, r) * (1.0 - smoothstep(0.70, 0.75, r))
			var blade := 0.5 + 0.5 * sin(atan2(dy, dx) * 12.0 + r * 5.0)
			k = maxf(k, iris * (0.20 + 0.22 * smoothstep(0.25, 0.75, blade)) * (1.25 - 0.7 * r))
			k = maxf(k, smoothstep(0.80, 0.85, r) * 0.26)                                         # the rim
			data[y * N * 2 + x] = int(clampf(maxf(k, 0.035), 0.0, 1.0) * 255.0)
	var im := Image.create_from_data(N * 2, N, false, Image.FORMAT_L8, data)
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)

## The Crane Bot's visor (two slanted bars, energy 6 to 20): three rows of square lamps, the middle row brightest.
static func visor(m: StandardMaterial3D) -> void:
	if not ON: return
	if _bar == null: _bar = _make_bar()
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	m.emission_texture = _bar
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

## One BoxMesh face is a third of the picture wide and half of it high, so the pattern repeats 3 x 2.
static func _make_bar() -> ImageTexture:
	const FW := 192; const FH := 64
	var data := PackedByteArray(); data.resize(FW * 3 * FH * 2)
	for y in FH * 2:
		var fy := fposmod((y % FH + 0.5) / FH * 3.0, 1.0); var row := int((y % FH) * 3.0 / FH)
		for x in FW * 3:
			var fx := fposmod((x % FW + 0.5) / FW * 9.0, 1.0)
			var d := maxf(absf(fx - 0.5), absf(fy - 0.5))
			var on := 1.0 - smoothstep(0.34, 0.42, d)
			var k := on * ((0.62 if row == 1 else 0.2) + (0.38 if row == 1 else 0.12) * (1.0 - smoothstep(0.0, 0.3, d)))
			data[y * FW * 3 + x] = int(maxf(k, 0.02) * 255.0)
	var im := Image.create_from_data(FW * 3, FH * 2, false, Image.FORMAT_L8, data)
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)
