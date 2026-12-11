extends RefCounted
## pop222: late file. Distance pop-in on the PC tier: still pieces with a draw distance dither away before
## their cut-off instead of vanishing (level/pop222/pop222.gd). Forward+ PC only (`--pop222-force` runs it on
## gl_compatibility for test stills). `--no-pop222` turns it off.
## `--pop222-probe[=<secs>]` (+ `--pop222-route`, `--pop222-each`) adds the pop counter (pop222_probe.gd).
const Device := preload("res://scripts/device.gd")

static func build(L) -> void:
	var a := OS.get_cmdline_user_args()
	var fp := RenderingServer.get_current_rendering_method() == "forward_plus" or a.has("--pop222-force")
	if Device.tier() == "pc" and fp and not a.has("--no-pop222"):
		var n: Node = load("res://scripts/level/pop222/pop222.gd").new(); n.name = "Pop222"; L.add_child(n)
	for s in a:
		if s == "--pop222-probe" or s.begins_with("--pop222-probe="):
			var p: Node = load("res://scripts/level/pop222/pop222_probe.gd").new(); p.name = "Pop222Probe"; L.add_child(p)
