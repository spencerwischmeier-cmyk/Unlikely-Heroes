extends RefCounted
## vfix498: late file. Fades in what still appeared whole (level/vfix498/vfix498.gd).
const Device := preload("res://scripts/device.gd")

static func build(L) -> void:
	var a := OS.get_cmdline_user_args()
	if a.has("--no-vfix498") or a.has("--no-pop493"): return
	var fp := RenderingServer.get_current_rendering_method() == "forward_plus" or a.has("--pop222-force")
	if Device.tier() == "pc" and fp:
		var n: Node = load("res://scripts/level/vfix498/vfix498.gd").new(); n.name = "Vfix498"; L.add_child(n)
