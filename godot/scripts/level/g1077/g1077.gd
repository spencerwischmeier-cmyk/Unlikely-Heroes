extends RefCounted
## g1077 (`--no-g1077` = off, PC only): marks and fires with nothing under them, found by measuring every flat see-through piece and
## every scorch mark against what is drawn (main after PR 593).
##  - nine of g810's relaid paving patches on the docks stuck out over the pier's edge, up to 1.5 m into the air: i919 slides floor stains
##    back, but g810's patches have a kind of their own ("decal_slab810") that it didn't know. They go through i919 now (i919.gd);
##  - at the Crane Bot's arena five drums and a burning heap stood in the air beside the stage, 1 to 2 m past its rails. They stand on
##    the foundry's floor behind the stage now (arena_look.gd). Same number, no colliders before or after, same dice.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g1077") and Device.tier() == "pc"
