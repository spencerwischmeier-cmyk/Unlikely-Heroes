extends RefCounted
## g966 (no glowing blobs around far props while they thin out, with 4x MSAA on): see scripts/level/g966/g966.gd. Forward+ PC only
## (`--g966-force`: also on gl_compatibility and headless). `--no-g966` = off.
const Device := preload("res://scripts/device.gd")
static func build(L) -> void:
	var a := OS.get_cmdline_user_args()
	if Device.tier() != "pc" or a.has("--no-g966"): return
	if RenderingServer.get_current_rendering_method() != "forward_plus" and not a.has("--g966-force"): return
	var n: Node = (load("res://scripts/level/g966/g966.gd") as Script).new(); n.name = "G966"; L.add_child(n)
