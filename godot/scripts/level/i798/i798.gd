extends RefCounted
## i798 (level 1, PC tier): what i656 and i761 made tip is also hit as what it is drawn as. Most of these props share a collider
## with their pier or street, so a shot at a wooden crate, a rug or a stool threw steel sparks and rang.
##  - a shot or the wrench on one of them answers as the material below (sound, chips, dust and mark of fx496 / impactfx336);
##  - the docks' steel drums ring when they tip, they no longer thud like crates;
##  - an enemy's shot that ends on one tips it too, softer than his own.
## `--no-i798` = off. Report: /mnt/project-files/manager/i798/report.md. Existing sounds and effects only; no damage changes.
static var OFF: bool = OS.get_cmdline_user_args().has("--no-i798")
static func on() -> bool: return not OFF

const ENEMY := 0.6               # how hard an enemy's shot knocks (his own = 1)
const REACH := 0.12              # m: a hit this close to a thing's box is on it
## the thing's name in i656 -> its surface. What is not here keeps the answer it had
const MADE := {
	"crates": "wood", "cable_spool": "wood", "crate_small": "wood", "crate_large": "wood", "kit_crate_small": "wood", "kit_crate_large": "wood",
	"dk_crates_a": "wood", "dk_crates_b": "wood", "dk_net_rack": "wood", "ms_cable_drum": "wood", "sawhorse": "wood",
	"mk_barrel": "wood", "mk_barrels": "wood", "mk_baskets": "wood", "mk_crate_stack": "wood", "mk_crate_spill": "wood", "mk_crate_fruit": "wood",
	"mk_stools": "wood", "mk_produce_table": "wood", "mk_spice_shelf": "wood", "mk_handcart": "wood", "mk_handcart_tipped": "wood",
	"barrels": "metal", "dk_barrels": "metal", "barrel": "metal", "kit_barrel": "metal", "hazard_barrier": "metal", "luggage_cart": "metal",
	"mk_hover_barrow": "metal", "mk_cargo_trike": "metal", "ms_junction": "metal", "ms_transformer": "metal",
	"mk_jars": "stone", "cone": "rubber",
	"mk_rug_rolls": "cloth", "mk_tarp_pile": "cloth", "mk_sacks": "cloth", "mk_spice_sacks": "cloth", "sandbags": "cloth",
	"duffel": "cloth", "mk_parasol_teal": "cloth", "mk_parasol_red": "cloth",
	"garden_can": "metal", "garden_barrow": "metal", "garden_rake": "wood", "garden_sack": "cloth",      # i1067
}
## i656's row for a thing, with the tipping sound that fits
const DRUM := ["rock", "props", 0.055, 14.0, 3.6, "s50_bucket_clang", -14.0, 0.6]
static func row(nm: String, w: Array) -> Array: return DRUM if on() and nm in ["barrels", "dk_barrels"] else w
