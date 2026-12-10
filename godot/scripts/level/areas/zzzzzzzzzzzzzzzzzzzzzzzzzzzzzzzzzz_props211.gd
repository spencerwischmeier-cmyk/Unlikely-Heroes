extends RefCounted
## props211: late file. Interactive props respond reliably (shoot, melee, bump, jump): scripts/level/props211/props211.gd.
## `--no-props211` turns it off; `--props211-probe` (dev) runs every reactive prop type through the five actions.
static func build(L) -> void:
	var args := OS.get_cmdline_user_args()
	if "--props211-probe" in args:
		var P: Node = load("res://scripts/level/props211/props211_probe.gd").new(); P.name = "Props211Probe"; L.add_child(P)
	if "--no-props211" in args: return
	if ResourceLoader.exists("res://scripts/level/props211/props211.gd"):
		var F: Node = load("res://scripts/level/props211/props211.gd").new(); F.name = "Props211"; L.add_child(F)
