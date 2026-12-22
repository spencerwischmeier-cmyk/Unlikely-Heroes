extends RefCounted
## eye509 (`--no-eye509` leaves it out; PC only): the glowing eyes and hat lamps enemy.add_eye makes were coarse balls
## of one flat, blown-out colour. Each now reads as a lamp behind a lens: a bright core, a bladed iris and a rim. It is a
## picture multiplied into the eye's own glow, so colour, energy, blinking, the squint, the white hit flash and every
## warning flare work as before. Same size and place. Bots only: Dodger's eyes are not made here.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-eye509") and preload("res://scripts/device.gd").tier() == "pc"
const N := 256
static var _tex: ImageTexture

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
