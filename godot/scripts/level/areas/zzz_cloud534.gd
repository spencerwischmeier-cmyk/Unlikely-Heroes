extends RefCounted
## cloud534: late file. The high clouds are cloud-shaped (level/cloud534/cloud534.gd).
const Device := preload("res://scripts/device.gd")

static func build(L) -> void:
	if Device.tier() != "pc" or OS.get_cmdline_user_args().has("--no-cloud534"): return
	var n: Node = load("res://scripts/level/cloud534/cloud534.gd").new(); n.name = "Cloud534"
	L.add_child(n)
