extends RefCounted
## g745 (`--no-g745` = off, PC only): the floor paint, scorch marks, glowing cracks and rust runs of Container Row and the Crane Bot
## arena (look52, arenafloor) are sharp up close. They were small pictures made at start-up and stretched over up to 22 m (as little
## as 9 px a metre). Now the same shapes come from textures/g745, 4 to 5 times finer (made by g745_gen.gd). Same places, sizes, colours.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g745")
## g814 (`--no-g814`): the same for the double arrows, and the arena's entry arrows stand clear of the open grate they were painted across
static var G814: bool = ON and not Device.lite() and not OS.get_cmdline_user_args().has("--no-g814")

## the sharp picture for one of look52_kit's cache keys, or null (off, a phone, or a mark that has none)
static func tex(key: String) -> Texture2D:
	if not ON or Device.lite(): return null
	var p := "res://textures/g745/%s.png" % key
	return load(p) if ResourceLoader.exists(p) else null
