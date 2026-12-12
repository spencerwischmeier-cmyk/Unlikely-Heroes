extends RefCounted
## draw309: draw calls and visible objects per frame (`--no-draw309` turns it off).
## The static batcher (systems/zzz_batcher.gd) merged two kinds of still pieces only on phones, though both draw the
## same once merged on any renderer (perf67, verified there):
##   - pieces whose shader works from world position and normal only (kitbash.gdshader: the junkyard's blocks and
##     rope edges, object-space data baked per vertex; worn_surface) - ~1,070 junkyard pieces on PC
##   - still dressing parented under the area "life" nodes whose scripts only move the nodes they hold (gardens,
##     docks, terrace, mast, yard looks; LIFE_OK) - ~900 pieces
## pc_merge() turns both on for the PC build too.
static var ON := not OS.get_cmdline_user_args().has("--no-draw309")

static func pc_merge() -> bool:
	return ON
