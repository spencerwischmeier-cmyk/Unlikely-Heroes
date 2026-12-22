extends RefCounted
## eye509 (`--no-eye509` leaves it out; PC only): the glowing eyes and hat lamps enemy.add_eye makes were coarse balls
## of one flat, blown-out colour. Each now reads as a lamp behind a lens: a bright core, a bladed iris and a rim. It is a
## picture multiplied into the eye's own glow, so colour, energy, blinking, the squint, the white hit flash and every
## warning flare work as before. Same size and place. Bots only: Dodger's eyes are not made here.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-eye509") and preload("res://scripts/device.gd").tier() == "pc"
## Greyscale pictures, loaded with this script so the first enemy costs nothing (painting them in script took 65 ms and 25 ms).
## The lens follows the ball's own mapping, so its rings stay round; the front (+Z) is on the seam, half way down.
## The bar repeats 3 x 2, because one BoxMesh face is a third of the picture wide and half of it high.
static var _tex: Texture2D = load("res://textures/fx/eye509_lens.png") if ON else null
static var _bar: Texture2D = load("res://textures/fx/eye509_bar.png") if ON else null

## `m` and `sm` are the new eye's own material and ball (facing +Z).
static func lens(m: StandardMaterial3D, sm: SphereMesh) -> void:
	if not ON: return
	sm.radial_segments = 32; sm.rings = 16
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	m.emission_texture = _tex
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

## The Crane Bot's visor (two slanted bars, energy 6 to 20): three rows of square lamps, the middle row brightest.
static func visor(m: StandardMaterial3D) -> void:
	if not ON: return
	m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	m.emission_texture = _bar
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
