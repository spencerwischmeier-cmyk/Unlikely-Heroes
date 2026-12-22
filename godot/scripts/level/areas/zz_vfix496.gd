extends RefCounted
## vfix496: late file. Fades the pieces pop222 and pop493 leave popping (level/vfix496/vfix496.gd).
const Device := preload("res://scripts/device.gd")

static func build(L) -> void:
	var a := OS.get_cmdline_user_args()
	if a.has("--no-vfix496"): return
	var fp := RenderingServer.get_current_rendering_method() == "forward_plus" or a.has("--pop222-force")
	if Device.tier() == "pc" and fp and not a.has("--no-pop493") and not a.has("--no-vfix496-pops"):
		var n: Node = load("res://scripts/level/vfix496/vfix496.gd").new(); n.name = "Vfix496"; L.add_child(n)
