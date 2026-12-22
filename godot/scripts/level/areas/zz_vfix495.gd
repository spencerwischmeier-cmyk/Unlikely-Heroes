extends RefCounted
## vfix495: late file. Starts the grind rail fade (level/vfix495/vfix495.gd), on the same tier and renderer as pop222.
const V := preload("res://scripts/level/vfix495/vfix495.gd")
const Device := preload("res://scripts/device.gd")

static func build(L) -> void:
	var fp := RenderingServer.get_current_rendering_method() == "forward_plus" or OS.get_cmdline_user_args().has("--pop222-force")
	if Device.tier() == "pc" and fp and V.on("rails"):
		var n: Node = V.new(); n.name = "Vfix495"; L.add_child(n)
