extends RefCounted
## g660 (PC only, `--no-g660` = off): no colour bands in the sky, the sun's halo, the clouds and the haze over the far city.
## The grade's curve (main.gd _grade()) was stored in 256 steps of 8 bits, so every smooth blend went through a staircase:
## rings round the sun, contour lines in the cloud sea. Here the same curve is kept in full precision, and the finished picture
## gets the engine's half-step dither (debanding), which the coarse curve had cancelled out: it takes both.
## Same grade: no colour moves by more than the rounding that is gone (under 1/255). Tonemap, glow, exposure untouched.
## `--g660-probe` (headless) checks the curve against main.gd's and prints PASS or FAIL.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g660") and preload("res://scripts/device.gd").tier() == "pc"

static func grade(t: GradientTexture1D) -> Texture2D:
	if not ON: return t
	var im := Image.create_empty(t.width, 1, false, Image.FORMAT_RGBAF)
	for i in t.width: im.set_pixel(i, 0, t.gradient.sample(float(i) / float(t.width - 1)))
	return ImageTexture.create_from_image(im)

static func view(vp: Viewport) -> void:
	if ON: vp.use_debanding = true

static func probe(main: Node) -> void:
	if not OS.get_cmdline_user_args().has("--g660-probe"): return
	var was: GradientTexture1D = main._grade()
	var tex: Texture2D = main.env.adjustment_color_correction
	var good: bool = main.get_viewport().use_debanding == ON and (tex is ImageTexture) == ON
	var worst := 0.0
	if ON:
		var im := tex.get_image()
		good = good and im.get_format() == Image.FORMAT_RGBAF and im.get_width() == was.width
		for i in was.width:
			var a := im.get_pixel(i, 0); var b := was.gradient.sample(float(i) / float(was.width - 1))
			worst = maxf(worst, maxf(absf(a.r - b.r), maxf(absf(a.g - b.g), absf(a.b - b.b))))
	good = good and worst < 0.0001
	print("[g660] %s: on %s, curve %s, off the gradient by %.6f at most, debanding %s" % ["PASS" if good else "FAIL", ON,
		tex.get_class(), worst, main.get_viewport().use_debanding])
	main.get_tree().quit(0 if good else 1)
