extends RefCounted
## rod557: late file. The rods under the grind rails thin out into the haze below the decks (level/rod557/rod557.gd).
const Device := preload("res://scripts/device.gd")

static func build(L) -> void:
	if Device.tier() != "pc" or OS.get_cmdline_user_args().has("--no-rod557"): return
	var n: Node3D = load("res://scripts/level/rod557/rod557.gd").new(); n.name = "Rod557All"
	L.add_child(n)
	n.build(L)
