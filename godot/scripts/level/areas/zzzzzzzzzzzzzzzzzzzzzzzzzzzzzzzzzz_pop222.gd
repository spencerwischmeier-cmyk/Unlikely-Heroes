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
		var D := preload("res://scripts/level/draw498/draw498.gd")
		if D.ON: n.d498 = D.new(); n.d498.name = "Draw498"; L.add_child(n.d498)   # draw498: the shadow stand-ins it makes are drawn in groups
		var D506 := preload("res://scripts/level/draw506/draw506.gd")   # draw506: props of many materials cast from one surface
		if D506.on(): var n6: Node = D506.new(); n6.name = "Draw506"; L.add_child(n6)
	var O738 := preload("res://scripts/level/o738/o738.gd")   # o738: small pieces stop casting where their shadow is too small to see
	if O738.wanted(): var n7: Node = O738.new(); n7.name = "O738"; L.add_child(n7)
	var O1053 := preload("res://scripts/level/o1053/o1053.gd")   # o1053: single props of many materials cast in one draw
	if O1053.wanted(): var n8: Node = O1053.new(); n8.name = "O1053"; L.add_child(n8)
	if Device.tier() == "pc" and fp and not a.has("--no-pop493"):   # pop493: the yard, its life scene and the chaos haze fade too
		var n4: Node = load("res://scripts/level/pop493/pop493.gd").new(); n4.name = "Pop493"; L.add_child(n4)
	for s in a:
		if s == "--pop222-probe" or s.begins_with("--pop222-probe="):
			var p: Node = load("res://scripts/level/pop222/pop222_probe.gd").new(); p.name = "Pop222Probe"; L.add_child(p)
