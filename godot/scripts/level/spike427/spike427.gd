extends RefCounted
## spike427 (H227, 2026-12-15): the one-off hitches near a fight's start. `--no-spike427` turns every fix off.
## Found with perf193's `--p193-spike=8` over the plaza, docks, yard_row and gardens fights (1,500 frames from 3 s),
## then a step timer inside each culprit. A spike that came back at the same step in every fight was taken as real;
## the rest (single 8-15 ms callbacks at random places) as the shared box. Fixes, each in the system's own script:
##   machsnd357  its machine census (12 s in: two whole-tree searches and a name test on ~25,600 nodes, 93-104 ms in one
##               frame) walks the tree a slice a frame (pre-order, the order find_children gave) and binds in the
##               frame the walk ends, from the same lists, in the same order.
##   walla376    its 8 crowd-bed scans (2-60 s in: two whole-level searches, 37-63 ms each) walk the level once, a slice
##               a frame (same list, same order), then look over the players added since (SceneTree.node_added), kept
##               by instance id.
##   snd257      its 4 s scan looked for five host nodes by name over the whole tree (10-17 ms each time): a host once
##               found is kept (by instance id) while it is still in the tree with that name.
##   emit347     its 5 s search for AmbientEmitters nodes over the whole tree (10-18 ms): one search, then the
##               AmbientEmitters nodes added since (node_added; the name is checked when used, as before).
##   fly339      the nearest-first sort of its ~13,500 pieces (a GDScript comparator, 44-62 ms in one frame) buckets
##               the pieces by distance a slice a frame, sorts the distances natively and rebuilds the list a slice a
##               frame; a big mesh's triangle list (mem319.faces, up to 8 ms) is read a
##               slice a frame inside fly339's own 2.5 ms budget.
##   pop222      its fade pass took 600 nodes a frame whatever they cost (8-57 ms frames for ~2 s): the same walk now
##               also stops when its 2.5 ms are spent.
##   grind315    finding rails31 walked every node in the tree asking for its script (40 ms): it is Main's "Rails31"
##               system node (main.gd names systems by file); the whole-tree search is kept as the fallback.
##   fix129      the first hornet of a level searched the whole level for scrap heaps in its physics step (55-85 ms,
##               "main.gd" in perf193: the new bots are not marked yet): spike427_walk.gd lists them from the level's
##               first frame (a walk a slice a frame, plus node_added for ones placed later) and fix129 makes the same
##               boxes from that list at the first hornet (or searches as before if the walk isn't done).
##   clip231     its citizen walk over Main (~30,000 nodes, 31-46 ms, twice) is done a slice a frame and reused; the
##               reactive props it moves come from the same walk (no root search, 15-20 ms).
static var ON := not OS.get_cmdline_user_args().has("--no-spike427")
const SLICE_US := 2500
## `--spike427-check`: each fixed lookup is also done the old way, and the two compared; one line per difference,
## and at the quit "[spike427-check] N checks, M differences"
static var CHECK := OS.get_cmdline_user_args().has("--spike427-check")
static var checks := 0
static var diffs := 0
static var _hooked := false
static var _kinds := {}      # check name (digits dropped) -> count
static func check(what: String, same: bool, detail := "") -> void:
	checks += 1
	var k := what.rstrip("0123456789 ")
	_kinds[k] = int(_kinds.get(k, 0)) + 1
	if not same:
		diffs += 1
		print("[spike427-check] DIFF %s %s" % [what, detail])
	if not _hooked:
		_hooked = true
		var t := Engine.get_main_loop() as SceneTree
		if t: t.root.tree_exiting.connect(func(): print("[spike427-check] %d checks, %d differences %s" % [checks, diffs, str(_kinds)]))
