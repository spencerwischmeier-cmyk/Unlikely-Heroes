extends RefCounted
## spike435 (H235, 2026-12-15): the rest of the one-off hitches near a fight's start (spike427 did the first set).
## `--no-spike435` turns every fix off. Found the same way: perf193 `--p193-spike=8` over the plaza, docks, yard_row and
## gardens fights, then a step timer inside each culprit; each fixed step came back at the same place in every fight.
##   smoke383    its emitter scans (physics frames 4, 95 and 400) started with one whole-level find_children (18-27 ms):
##               the level is walked a slice a frame instead, adopting the particles in the same (pre-)order, then
##               the fog volumes, as before.
##   blast393    its litter-shader patch pass (frames 100 and 420: a whole-level search for MultiMeshes and a look at
##               each one's shader, 20-28 ms) walks the level a slice a frame and looks at each MultiMesh as it meets it.
##   sky208      its obstacle gather began with six name searches and a whole-level find_children (27 ms): one walk,
##               a slice a frame, gives the same list (as instance ids) in the same order and the same first matches;
##               its box grid is filled a slice a frame (8-18 ms in one), and DocksAnim / RouteLife come from the
##               walk's first matches instead of two more whole-level name searches.
##   snd257      its first scan searched the whole tree for five host nodes by name (9-10 ms): a walk during the 3 s
##               before that scan finds them (first match in find_child's order); spike427's cache keeps them.
##   dodger199   its prop grid (6 s in: a whole-level find_children of MeshInstance3D, 24-25 ms; this frame also
##               showed up as "ears326", the node next to it) is built from a walk a slice a frame.
##   seat109     its scan judged a MultiMesh's instances all in one go (up to 36 ms for one node) and sorted its lists
##               in one frame (24-29 ms): instances are judged a slice at a time in the same order, and the sorts are
##               split over three frames (keys, the engine's sort, the rebuild), with the same keys.
##   eground328  the first roller of a fight built its lowest-point table in its physics step (14-23 ms): the tables
##               of the roller models' meshes are made while the level loads, a slice a frame, and kept by the same
##               key eground328 shares them by (mesh size and vertex count).
##   clip231     (spike427's citizen walk) leaves out citizens made while it goes on, like the one search it replaced
##               (with --spike427-check it differed now and then in the docks: a citizen spawned mid-walk).
## Every walk (class Walk below) sees the tree as it was when it began, like the one search it replaces: nodes made
## while it goes on are left out. Nothing is kept by Node or Object: walks and lists hold instance ids.
static var ON := not OS.get_cmdline_user_args().has("--no-spike435")
const SLICE_US := 2500

## `--spike435-check`: each fixed lookup is also done the old way, and the two compared; one line per difference,
## and at the quit "[spike435-check] N checks, M differences {kind: count}"
static var CHECK := OS.get_cmdline_user_args().has("--spike435-check")
static var checks := 0
static var diffs := 0
static var _kinds := {}
static var _hooked := false
static func check(what: String, same: bool, detail := "") -> void:
	checks += 1
	_kinds[what] = int(_kinds.get(what, 0)) + 1
	if not same:
		diffs += 1
		print("[spike435-check] DIFF %s %s" % [what, detail])
	if not _hooked:
		_hooked = true
		var t := Engine.get_main_loop() as SceneTree
		if t: t.root.tree_exiting.connect(func(): print("[spike435-check] %d checks, %d differences %s" % [checks, diffs, str(_kinds)]))

## A walk over a node's descendants (not the node itself), in find_children's pre-order, a slice at a time, of the
## tree as it was when the walk began: nodes added since (SceneTree.node_added) are passed over, as the one search
## would never have seen them. Kept as instance ids. step(until, visit) calls visit(node) for each node and returns
## true once the walk is done.
class Walk extends RefCounted:
	var _stack: Array = []
	var _new := {}           # instance ids of the nodes added since the walk began
	var done := false
	const O870 := preload("res://scripts/level/o870/o870.gd")
	var _no := -1            # the tick it was last sent away in
	func _init(root: Node) -> void:
		var ch := root.get_children()
		for k in range(ch.size() - 1, -1, -1): _stack.append(ch[k].get_instance_id())
		root.get_tree().node_added.connect(_added)
	func _added(n: Node) -> void:
		_new[n.get_instance_id()] = true
	func step(until: int, visit: Callable) -> bool:
		if O870.not_yet(_no): _no = Engine.get_physics_frames(); return false      # o897: two shares a drawn frame, not eight
		var n := 0
		while not _stack.is_empty():
			var id: int = _stack.pop_back()
			if _new.has(id): continue
			var nd = instance_from_id(id)
			if nd == null or not is_instance_valid(nd): continue
			var node: Node = nd
			visit.call(node)
			var ch := node.get_children()
			for k in range(ch.size() - 1, -1, -1): _stack.append(ch[k].get_instance_id())
			n += 1
			if n % 32 == 0 and Time.get_ticks_usec() >= until: return false
		done = true
		var t := Engine.get_main_loop() as SceneTree
		if t and t.node_added.is_connected(_added): t.node_added.disconnect(_added)
		_new = {}
		return true

## a walked list against the old search's list taken when the walk began (both as instance ids): the same if every node
## of the old list still in the tree is in the walked one, in the same order. Nodes made while the walk went on (the old
## search could not have seen them) are counted apart and named, and not a difference.
static var added := 0
static func compare(what: String, walked: Array, snap: Array) -> void:
	var live := snap.filter(_alive)
	var in_snap := {}
	for id in snap: in_snap[id] = true
	var w2 := walked.filter(func(id): return in_snap.has(id))
	var extra := walked.filter(func(id): return not in_snap.has(id))
	var w_live := w2.filter(_alive)
	added += extra.size()
	var names := extra.slice(0, 4).map(_name)
	check(what, w_live == live, "walked %d (of them %d made meanwhile %s), old %d (%d still in the tree)" % [walked.size(), extra.size(), str(names), snap.size(), live.size()])
	if not extra.is_empty(): print("[spike435-check] %s: %d nodes made while the walk went on %s" % [what, extra.size(), str(names)])

static func _alive(id) -> bool:
	var q = instance_from_id(int(id))
	return q != null and is_instance_valid(q) and (q as Node).is_inside_tree()
static func _name(id) -> String:
	var q = instance_from_id(int(id))
	return String((q as Node).name) if q != null and is_instance_valid(q) else "?"

## the nodes (still valid and in the tree) of a list of instance ids
static func nodes(ids: Array) -> Array:
	var out: Array = []
	for id in ids:
		var q = instance_from_id(int(id))
		if q != null and is_instance_valid(q) and (q as Node).is_inside_tree(): out.append(q)
	return out
