extends RefCounted
## g901 (2026-12-23, `--no-g901` = off): the market's small goods (crate stacks, baskets, barrels, jars, sacks, stools, rug rolls)
## cast a sun shadow on the PC. They were left out because each is "a lot of little triangles" (market_look.gd's flush); since then
## the kits have far versions (lod511) and draw506 casts a whole prop with one draw. Their shadows are cast
## from the simpler shapes (BIAS) and last as long as the goods are drawn (g937). The hanging shop signs stay as they were.
const Device := preload("res://scripts/device.gd")
const BIAS := 0.25            # the simpler shapes come this much sooner: a shadow's edge hides it
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g901") and Device.tier() == "pc" and not Device.lite()

static func casts(mi: GeometryInstance3D, kit: String) -> bool:
	if not ON or kit.begins_with("mk_sign"): return false
	mi.set_meta(&"g901", true)
	return true
