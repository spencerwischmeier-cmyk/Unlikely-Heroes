extends RefCounted
## tower514: late file. Cloud wraps round the far towers where they go through the cloud layers (level/tower514/tower514.gd).
const Device := preload("res://scripts/device.gd")

static func build(L) -> void:
	if Device.tier() != "pc" or OS.get_cmdline_user_args().has("--no-tower514"): return
	var n: Node = load("res://scripts/level/tower514/tower514.gd").new(); n.name = "Tower514"
	L.add_child(n)
