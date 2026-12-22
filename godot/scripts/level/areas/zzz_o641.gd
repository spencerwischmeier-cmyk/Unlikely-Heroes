extends RefCounted
## o641 (a fade for the wide groups that still vanished in one frame, the arena gate drawn at any distance): see
## scripts/level/o641/o641.gd. Forward+ PC only, like pop222 (`--pop222-force`: also on gl_compatibility). `--no-o641` = off.
const Device := preload("res://scripts/device.gd")
static func build(L) -> void:
	var a := OS.get_cmdline_user_args()
	if Device.tier() != "pc" or a.has("--no-o641") or a.has("--no-pop222") or a.has("--no-pop493"): return
	if RenderingServer.get_current_rendering_method() != "forward_plus" and not a.has("--pop222-force"): return
	var n: Node = (load("res://scripts/level/o641/o641.gd") as Script).new(); n.name = "O641"; L.add_child(n)
