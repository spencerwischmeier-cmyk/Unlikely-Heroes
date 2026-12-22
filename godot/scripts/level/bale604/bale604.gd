extends RefCounted
## bale604 (`--no-bale604` leaves it out; PC only): the pressed scrap bales (the Junkyard's Sorting Works, the freight route
## and the cover in the Crane Bot arena) look like crushed sheet metal instead of soft striped clay. A shader only: the mesh,
## the straps, places, sizes, tints and colliders stay. junk_kit.mat("bale") asks for it.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-bale604") and preload("res://scripts/device.gd").tier() == "pc"

static func material() -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://scripts/level/bale604/bale604.gdshader"); m.resource_name = "bale604"
	return m
