extends RefCounted
## under500: late file. Engines and pier feet below the decks (level/under500/under500.gd).
const Device := preload("res://scripts/device.gd")

static func build(L) -> void:
	if Device.tier() != "pc" or OS.get_cmdline_user_args().has("--no-under500"): return
	var n: Node3D = load("res://scripts/level/under500/under500.gd").new(); n.name = "Under500"
	L.add_child(n)
	n.build(L)
