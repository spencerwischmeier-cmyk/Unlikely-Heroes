extends RefCounted
## once618 (2026-12-22, PC): a material's look is built once, not two or three times. `--no-o618` = as before.
## On the PC renderer every Shader object compiles its own text and pipelines, the moment a material that uses it is hung on a piece; a
## text rewritten after that compiles again, and the first one was for nothing. Counted on the real renderer (o618/report.md):
##   of()      one Shader object for one text. 20 of the level's 115 were exact copies (share501's idea, for main as it is now).
##   ready()   the sway shaders get the shared wind, blast and touch text (wind225.patch) when they are made. They were rewritten 4-7
##             frames into play, after their first look had been built and drawn. wind225 finds them done.
##   sharp()   vfx255 gives the level's smoke and dust cards their soft edges a frame into play and look99 gave the same materials the
##             anisotropic filter 10-80 frames later: two new shaders each. Now both at once, by look99's own rule.
##   on()      the drifting dust, mist and glints (env361..422, finds496) no longer ask to receive no shadows: they are unshaded, so they
##             never do, but the switch alone made another shader of the same look.
## Phones and the web build keep their old order (nothing here runs there).
const Device := preload("res://scripts/device.gd")
static var _off := OS.get_cmdline_user_args().has("--no-o618")
static var _by := {}      # text as made -> Shader
static var _pc = null
static func on() -> bool:
	if _off: return false
	if _pc == null: _pc = Device.tier() == "pc" and not Device.lite()
	return _pc

static func of(code: String, sways := false) -> Shader:
	var sh: Shader = _by.get(code) if on() else null
	if sh == null:
		sh = Shader.new(); sh.code = code
		if on(): _by[code] = sh
	if sways: ready(sh)
	return sh

## asked again after a Continue too: wind225.patch() leaves a finished text alone and only puts the shader back on its list
static func ready(sh: Shader) -> void:
	if not on() or sh == null: return
	var W: Script = load("res://scripts/level/wind225/wind225.gd")
	if not W.on(): return
	W.ensure(); W.patch(sh)

## the plants' shader files, right after foliage375 has edited them and before anything uses them
static func files() -> void:
	for p in ["res://shaders/leaf_clump.gdshader", "res://shaders/grass_tuft.gdshader"]:
		if ResourceLoader.exists(p): ready(load(p))

## the gardens' water: water351 made its ripples drift with the wind 2 s into play, one more look for the same water
static func water(sh: Shader, code: String) -> void:
	var W: Script = load("res://scripts/level/wind225/wind225.gd")
	var W351: Script = load("res://scripts/level/water351/water351.gd")
	if on() and W.on() and W351.ON and not W351.a("--no-water351-wind") and code.contains("float ripple(vec2 p)"):
		W.ensure(); code = W351._windy(code); sh.set_meta("o618_wind", true)
	sh.code = code

## look99's rule for one material of the level (it finds it done)
static func sharp(m: Material) -> void:
	if not on() or not (m is StandardMaterial3D) or not load("res://scripts/level/look99/look99.gd").on(): return
	var s := m as StandardMaterial3D
	if s.albedo_texture != null and s.texture_filter == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS:
		s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
