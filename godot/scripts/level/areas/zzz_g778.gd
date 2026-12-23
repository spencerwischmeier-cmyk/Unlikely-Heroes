extends RefCounted
## g778 (groups that visibly vanished in the distance draw farther and fade out): see scripts/level/g778/g778.gd. Forward+ PC only, like
## pop222 (`--pop222-force`: also on gl_compatibility). `--no-g778` = off.
const Device := preload("res://scripts/device.gd")
static func build(L) -> void:
	var a := OS.get_cmdline_user_args()
	if Device.tier() != "pc" or a.has("--no-g778") or a.has("--no-pop222"): return
	if RenderingServer.get_current_rendering_method() != "forward_plus" and not a.has("--pop222-force"): return
	var n: Node = (load("res://scripts/level/g778/g778.gd") as Script).new(); n.name = "G778"; L.add_child(n)
