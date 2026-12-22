extends RefCounted
## planet540: late file. The ringed planet and the moon are drawn in detail (level/planet540/planet540.gd).
const Device := preload("res://scripts/device.gd")

static func build(L) -> void:
	if Device.tier() != "pc" or OS.get_cmdline_user_args().has("--no-planet540"): return
	var n: Node = load("res://scripts/level/planet540/planet540.gd").new(); n.name = "Planet540"
	L.add_child(n)
