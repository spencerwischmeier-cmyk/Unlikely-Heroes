extends RefCounted
## o1051 (PC only, `--no-o1051` = the old way): what still looked through the whole level in one frame after New Game or Continue. Same results.
##   named    the crowd, the traffic and the areas' own nodes were each looked up by name through the whole level, six times in the first frame
##            of play. Each has one place, which is asked first; only if it isn't there does the old search run.
##   boxes    snag320's search for the small boxes beside each other, and the pairing, in shares of o870's purse instead of 50 to 60 ms in one tick
## (Its third part is data, with no switch: o801/averages.gd had none of the textures added since, 4 to 18 ms each; written again with `--o801-bake`.)
## `--o1051-check` does the old searches as well and prints any difference.
const O870 := preload("res://scripts/level/o870/o870.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o1051") and preload("res://scripts/device.gd").tier() == "pc"
static var CHECK := OS.get_cmdline_user_args().has("--o1051-check")
const PLACE := { "Crowd": "Panic", "Traffic": "Panic", "DocksAnim": "Spread_docks", "MastFX": "Spread_mast", "YardLife": "Spread_yard",
	"GardenLife": "Spread_west", "TerraceLife": "Spread_west", "RoofGardens": "Spread_west" }
const SLICE_US := 2000

## L.find_child(name, true, false)
static func named(L: Node, name: String) -> Node:
	if ON:
		var n := L.get_node_or_null("%s/%s" % [PLACE[name], name])
		if n != null:
			if CHECK: print("[o1051-check] %s: %s" % [name, "same" if n == L.find_child(name, true, false) else "DIFFERENT"])
			return n
	return L.find_child(name, true, false)

## goes on in a later tick once a share is used up; false: `owner` went meanwhile, stop
var _t0 := Time.get_ticks_usec()
func on(owner: Node) -> bool:
	if Time.get_ticks_usec() - _t0 < SLICE_US: return true
	if not await O870.frame(owner, true): return false
	_t0 = Time.get_ticks_usec()
	return true
