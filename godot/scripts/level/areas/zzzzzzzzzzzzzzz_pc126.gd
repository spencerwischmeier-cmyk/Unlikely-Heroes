extends RefCounted
## pc126: PC tier only (Windows build, Forward+). Does nothing on web/phone or under gl_compatibility.
## `--no-pc126` leaves it out. See level/pc126/pc126.gd for what it lifts.
const Device := preload("res://scripts/device.gd")
const Pc := preload("res://scripts/level/pc126/pc126.gd")

static func build(L) -> void:
	if Device.tier() != "pc" or OS.get_cmdline_user_args().has("--no-pc126"): return
	if RenderingServer.get_current_rendering_method() != "forward_plus" and not OS.get_cmdline_user_args().has("--pc126-force"): return
	var n := Pc.new(); n.name = "Pc126"
	L.add_child(n)
