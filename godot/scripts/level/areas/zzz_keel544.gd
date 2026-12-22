extends RefCounted
## keel544: late file. The rock cones under the islands have layers (level/keel544/keel544.gd).
const Device := preload("res://scripts/device.gd")

static func build(L) -> void:
	if Device.tier() != "pc" or OS.get_cmdline_user_args().has("--no-keel544"): return
	var n: Node = load("res://scripts/level/keel544/keel544.gd").new(); n.name = "Keel544"
	L.add_child(n)
