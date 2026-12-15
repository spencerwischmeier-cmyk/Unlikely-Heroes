extends RefCounted
## load454 (H254, 2026-12-15): load time and the first minute after the ~60 layers added since load312.
## `--no-load454` turns every fix off.
## Measured (headless, cloud box; report in the H254 reply): launch -> title, New Game / Continue -> control and Quit
## to Title -> Continue with load244's step timers. The new layers cost ~2 s on the first build, nearly all script
## compiling (load312's threaded compile already takes their scripts off the main thread on PC/phone builds: its list
## is written at the title, so new scripts join it by themselves), and ~0.2-0.5 s of real work on every build. Fixes,
## each giving the same result as before (`--load454-check` runs the old way beside the new and counts differences):
##  - gap379's seam pass (every Quit to Title / Continue too): the mover test walked each box piece's whole parent
##    chain (Up below), and the pair search tried every pair of the ~2,700 pieces: a cheap reach test now skips pairs
##    too far apart to make a seam before the full test.
##  - aniso366's material walk: its skip test walked every mesh's parent chain the same way (Up below).
##  - shade341's Dodger search on the first frame of every build (dodger() below).
## Nothing is kept by Node or Object: memos hold instance ids, and live only for one pass.
static var ON := not OS.get_cmdline_user_args().has("--no-load454")

## `--load454-check`: each fixed step is also done the old way, and the two compared; one line per difference,
## and at the quit "[load454-check] N checks, M differences {kind: count}"
static var CHECK := OS.get_cmdline_user_args().has("--load454-check")
static var checks := 0
static var diffs := 0
static var _kinds := {}
static var _hooked := false
static func check(what: String, same: bool, detail := "") -> void:
	checks += 1
	_kinds[what] = int(_kinds.get(what, 0)) + 1
	if not same:
		diffs += 1
		print("[load454-check] DIFF %s %s" % [what, detail])
	if not _hooked:
		_hooked = true
		var t := Engine.get_main_loop() as SceneTree
		if t: t.root.tree_exiting.connect(func(): print("[load454-check] %d checks, %d differences %s" % [checks, diffs, str(_kinds)]))

## "this node or one of its ancestors (up to, not including, `stop`) is such a node", asked for many nodes of one
## tree in one pass: each ancestor is tested once (gap379's mover test and aniso366's skip test walked every
## piece's whole chain of parents, testing each name against a word list). The same answer as the walk up.
class Up extends RefCounted:
	var memo := {}          # instance id -> answer
	var pred: Callable
	var stop_id := 0
	func _init(p: Callable, stop: Node = null) -> void:
		pred = p; stop_id = stop.get_instance_id() if stop != null else 0
	func hit(n: Node) -> bool:
		var chain := PackedInt64Array()
		var o: Node = n
		var r := false
		while o != null and o.get_instance_id() != stop_id:
			var id := o.get_instance_id()
			if memo.has(id): r = memo[id]; break
			chain.append(id)
			if pred.call(o): r = true; break
			o = o.get_parent()
		for id in chain: memo[id] = r
		return r

## shade341's Dodger search walked the whole tree (every node's script path) on the first frame of each build and
## when Dodger was missing: the follower is one of Main's own systems, so Main's children are looked at first and the
## whole-tree walk is left as the fallback (it finds the same node: there is one follower). Returns his drone, or null.
static func dodger(tree: SceneTree, is_it: Callable) -> Node3D:
	if not ON or Game.main == null: return null
	var d: Node3D = null
	for c in Game.main.get_children():
		if is_it.call(c): d = c.drone; break
	if CHECK and d != null:
		var old: Node3D = null
		for c in tree.root.find_children("*", "Node", true, false):
			if is_it.call(c): old = c.drone; break
		check("shade341 dodger", old == d)
	return d
