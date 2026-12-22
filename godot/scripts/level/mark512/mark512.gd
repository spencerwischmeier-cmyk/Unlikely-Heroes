extends RefCounted
## mark512 (`--no-mark512` leaves it out; PC only): what a blast leaves on the floor. fx59 drew every burn mark as the same
## smooth dark disc and its shock ring as a blurry 64 px band. The marks are now ragged soot thrown outwards (four shapes,
## one per slot in turn) and the ring has a crisp front with streaky dust behind it (art/mark512_textures.py). Same sizes,
## places, life, colours and strength; one texture lookup each, as before. One file per shape, not a sheet, because
## vfx498's floor painter takes a mark's texture whole.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-mark512") and preload("res://scripts/device.gd").tier() == "pc"
static var _soot: Array[StandardMaterial3D] = []

## fx59's burn mark slot `i`: its own material `m` with one of the four shapes.
static func soot(m: StandardMaterial3D, i: int) -> StandardMaterial3D:
	if not ON: return m
	if _soot.is_empty():
		for k in 4:
			var c := m.duplicate() as StandardMaterial3D
			c.albedo_texture = load("res://textures/fx/mark512_soot%d.png" % k); c.albedo_color.a = 0.8
			c.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			_soot.append(c)
	return _soot[i % 4]

static func ring(old: Texture2D) -> Texture2D:
	return load("res://textures/fx/mark512_ring.png") if ON else old
