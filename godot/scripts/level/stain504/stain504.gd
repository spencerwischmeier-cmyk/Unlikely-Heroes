extends RefCounted
## stain504 (`--no-stain504` = off, PC only): the stains, dust, cracks, tyre marks, grates, slabs, rust and drip marks painted on floors
## and walls by look46, look64 and look68 are sharp up close. Their masks were 64 px pictures made at start-up and stretched over up
## to 5.5 m (as little as 12 px a metre). Now the same shapes at 512 px come from textures/stain504 (made by stain504_gen.gd).
## Same places, sizes and colours; puddles are wet502's.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-stain504")

## the sharp mask for one kind, or null (off, a phone, or a kind that has none: the light pools are smooth anyway)
static func tex(set_: String, kind: String) -> Texture2D:
	if not ON or Device.lite(): return null
	var p := "res://textures/stain504/%s_%s.png" % [set_, kind]
	return load(p) if ResourceLoader.exists(p) else null
