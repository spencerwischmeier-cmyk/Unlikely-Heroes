extends RefCounted
## env451 routes: the walking routes between areas (the viaduct, the lantern bridge, the yard approach spans and
## causeways, the freight gangway) were long bare decks. Pennants along their outer rims every ~9 m (on brackets outside
## the rails) and a few soft steam plumes rising past the rims from under the lip; the light route haze that follows Vesk
## along them is in env451_air.gd. `--no-env451-routes` = off.
const R := preload("res://scripts/level/env451/areas/_rim.gd")
const NAMES := ["plaza_viaduct", "plaza_bridge_west", "pier_gangway", "yard_approach", "yard_approach_n", "causeway",
	"yard_approach_span", "causeway_2"]
static func build(L, B, host: Node3D) -> void:
	var pn: Array = R.pennants(L, B, host, NAMES, 9.0, 14, 1)
	R.log_pts("routes pennant", pn)
	R.log_pts("routes plume", R.plumes(L, host, NAMES, 22.0, 4, 0, pn))
