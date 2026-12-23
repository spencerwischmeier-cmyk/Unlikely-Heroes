extends RefCounted
## wall90: close-up detail for the plain Mats.surface() walls, rails and trims (plaza, market, terrace, junkyard,
## docks, gardens). StandardMaterial3D can't fade a detail layer by distance, so this is a mipmapped one: a
## small seamless grime/wear albedo (multiplied in, near white = no change) and a fine-grain bump normal, sampled on
## the same triplanar mapping as the surface but at a different frequency to the base texture. Far away the mipmaps
## average both to neutral (no change), close up the walls get mottled grime, edge-wear speckle and fine relief,
## so flat-coloured plaster and paint stop reading as plastic.
## Same material count and sharing as before (the batcher still merges by material instance): the detail textures
## are two shared images, no instance uniforms, no per-node materials. Not on phones (PC and desktop web only; the textures are 2 x 256 px): phones keep the old
## material. `--no-wall90` leaves everything as it was.
const Device := preload("res://scripts/device.gd")
const SETS := ["paint", "deck", "wood"]
static var _tx := {}

static func on() -> bool:
	return not Device.phone() and not OS.get_cmdline_user_args().has("--no-wall90")

static func _noise(seed_: int, freq: float, octaves := 4) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_; n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq; n.fractal_octaves = octaves
	return n

## seamless 256 px grime albedo around 0.9 (multiplied), plus a bump-derived normal; built once
static func _build() -> void:
	if _tx.has("a"): return
	var fine := preload("res://scripts/level/g871/g871.gd").grime()     # g871: the same, with grain instead of 1 cm lumps (`--no-g871`)
	if not fine.is_empty(): _tx["a"] = fine[0]; _tx["n"] = fine[1]; return
	var O735 := preload("res://scripts/level/o735/o735.gd")     # o735: as files, compressed (PC)
	var pa := O735.pic("grime_a"); var pn := O735.pic("grime_n")
	if pa and pn: _tx["a"] = pa; _tx["n"] = pn; return
	var s := 256
	var L244 := preload("res://scripts/level/load244/load244.gd")   # load244: drawn on an earlier run (same recipe)
	var ca := L244.image("wall90_a", "res://scripts/level/wall90/wall90.gd"); var cn := L244.image("wall90_n", "res://scripts/level/wall90/wall90.gd")
	if ca and cn: _tx["a"] = ImageTexture.create_from_image(ca); _tx["n"] = ImageTexture.create_from_image(cn); return
	var _t244 := Time.get_ticks_msec()
	var blot := _noise(11, 0.012, 3)   # blotches, a few cm to a hand across
	var grain := _noise(23, 0.09, 2)    # grain
	var spk := _noise(37, 0.22, 1)     # edge-wear speckle
	var img := Image.create(s, s, true, Image.FORMAT_RGB8)
	var bump := Image.create(s, s, false, Image.FORMAT_L8)
	for y in s:
		for x in s:
			# seamless: blend noise sampled at wrapped positions
			var b := _wrap(blot, x, y, s)
			var f := _wrap(grain, x, y, s)
			var p := _wrap(spk, x, y, s)
			var v := 0.9 + b * 0.09 + f * 0.05 - maxf(0.0, p - 0.45) * 0.3
			v = clampf(v, 0.0, 1.0)
			img.set_pixel(x, y, Color(v, v * 0.985, v * 0.96))
			bump.set_pixel(x, y, Color.from_hsv(0, 0, clampf(0.5 + f * 0.5 + p * 0.3, 0, 1)))
	img.generate_mipmaps()
	bump.bump_map_to_normal_map(0.8)
	bump.generate_mipmaps()
	_tx["a"] = ImageTexture.create_from_image(img)
	_tx["n"] = ImageTexture.create_from_image(bump)
	L244.store("wall90_a", "res://scripts/level/wall90/wall90.gd", img); L244.store("wall90_n", "res://scripts/level/wall90/wall90.gd", bump)
	if L244.LOG: print("[load244] wall90 grime drawn in %d ms" % (Time.get_ticks_msec() - _t244))

static func _wrap(n: FastNoiseLite, x: int, y: int, s: int) -> float:
	var u := float(x) / s; var v := float(y) / s
	var a := n.get_noise_2d(x, y); var b := n.get_noise_2d(x - s, y)
	var c := n.get_noise_2d(x, y - s); var d := n.get_noise_2d(x - s, y - s)
	return lerpf(lerpf(a, b, u), lerpf(c, d, u), v)

## add the detail layer to a surface material (call after the base setup)
static func apply(m: StandardMaterial3D, set: String) -> void:
	if not SETS.has(set) or not on(): return
	_build()
	m.detail_enabled = true
	m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	m.detail_uv_layer = BaseMaterial3D.DETAIL_UV_1
	m.detail_albedo = _tx["a"]
	m.detail_normal = _tx["n"]
