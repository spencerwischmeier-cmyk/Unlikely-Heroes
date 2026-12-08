extends RefCounted
## clean140: geometry defect audit tools (late file). Nothing here changes the level: every tool starts only from its own flag.
##   --clean140-scan          thin gaps between big pieces + props poking through thin tall walls (prints, then quits)
##   --clean140-feet          how far every skeleton's lowest bone sits above / below the floor it stands on
##   --clean140-floor         physics floor height vs the highest visible surface under it on a 1.5 m grid
##   --clean140-tour=<prefix>@<spec>  free-camera stills and probes from a spec file (see clean140/clean140_tour.gd)
##   --clean140-route=<prefix>,<s>    a still every <s> seconds while a story-auto run walks the level
## Run the scans headless; the tour and route tools need a rendering run (xvfb-run, gl_compatibility).
const D := "res://scripts/level/clean140/"

static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--clean140-scan": _add(L, "clean140_scan.gd")
		elif a == "--clean140-feet": _add(L, "clean140_feet.gd")
		elif a == "--clean140-floor": _add(L, "clean140_floor.gd")
		elif a.begins_with("--clean140-tour="):
			var t := _add(L, "clean140_tour.gd"); t.spec = a.substr(16)
		elif a.begins_with("--clean140-route="):
			var rp := a.substr(17).split(",")
			var ro := _add(L, "clean140_route.gd"); ro.prefix = rp[0]
			if rp.size() > 1: ro.every = float(rp[1])

static func _add(L: Node, file: String) -> Node:
	var n: Node = load(D + file).new(); n.name = "Clean140_" + file.get_basename()
	L.add_child(n)
	return n
