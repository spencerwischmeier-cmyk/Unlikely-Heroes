extends RefCounted
## g877 (no colour jump when a group of props starts to thin out in the distance): see scripts/level/g877/g877.gd. Forward+ PC only, like
## pop222 (`--pop222-force`: also on gl_compatibility). `--no-g877` = off.
const Device := preload("res://scripts/device.gd")
static func build(L) -> void:
	var a := OS.get_cmdline_user_args()
	if Device.tier() != "pc" or a.has("--no-g877") or a.has("--no-pop222"): return
	if RenderingServer.get_current_rendering_method() != "forward_plus" and not a.has("--pop222-force"): return
	var n: Node = (load("res://scripts/level/g877/g877.gd") as Script).new(); n.name = "G877"; L.add_child(n)
