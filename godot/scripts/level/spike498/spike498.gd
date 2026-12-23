extends RefCounted
## spike498 (2026-12-22): one-off hitches still left in the Container Row and Crane Bot fights (perf193
## `--p193-spike=4` beside `--spike294-log`), on top of perf496. `--no-spike498` turns every fix off; PC only.
##   craft452    when sky208's box list is ready (about 11 s after a load) the far airships' ghost boxes were sorted out
##               and the boxes near their lanes listed in one tick. Both are sums over plain boxes, so a worker
##               thread does them (Setup): the same lists, and what needs them starts a few frames later, as it
##               already waited for sky208. Then for four seconds the lifted sky car lanes were moved and baked
##               again every frame: the worker builds and bakes the next step's curves (Step), the frame puts them in.
## Then the one-off searches and passes that came back at the same moment 8-40 s after a load (calm plaza, and the two
## fights), each a slice a frame now with the same result (Walk: find_children's list in tree order):
##   fix371      its search for the arena blocks' lips, run from cam187's refresh, twice after a load (55-120 ms)
##   sway300     its search (40 ms); one flat sky piece was looked up in thousands of empty grid cells (80-140 ms): the zones'
##               own cells are asked instead; its 500 pieces a frame whatever they cost stop after 2.5 ms
##   audio       audio_director's six area beds, and its loops on lifts, turbines and kiosks, loaded in one frame each
##               (56-110 ms with its search for the turbines by name)
##   rails31, liberation, wind225, cam220   their whole-level searches (25-45 ms each)
##   anim349     a new kind of person's clips were all measured in the frame it joined (17-33 ms): a clip at a time first
##   walla376    its table of sound names, a sound a frame, and the crowd looked up where it is first (28 ms)
##   birds377    every 3 s for the first 150 s, ten whole-level name searches in one frame (12-31 ms): one name a frame
## `--spike498-check` does each step the old way too and prints any difference.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-spike498") and Device.tier() == "pc" and not OS.has_feature("web")
static var CHECK := OS.get_cmdline_user_args().has("--spike498-check")

const SLICE_US := 2500

static var checks := 0
static var diffs := 0
static var _hooked := false
static func check(what: String, same: bool) -> void:
	checks += 1
	if not same: diffs += 1; print("[spike498-check] DIFFERENT %s" % what)
	if not _hooked:
		_hooked = true
		(Engine.get_main_loop() as SceneTree).root.tree_exiting.connect(func(): print("[spike498-check] %d checks, %d differences" % [checks, diffs]))


## craft452's one-off lists, on a worker thread. It is handed copies only: the box list and the far lanes' ends.
class Setup extends RefCounted:
	var boxes: Array            # sky208's boxes (AABB)
	var segs: Array = []        # [a, b] of each far airship lane
	var has_docks := false
	var docks_id := 0           # its node, kept by id
	var real: Array = []        # craft452.real_boxes' answer
	var far: Array = []         # craft452._far's box list
	var stop := false
	var task := -1

	func start(b: Array, docks: Node) -> void:
		boxes = b.duplicate(); has_docks = docks != null
		if docks:
			docks_id = docks.get_instance_id()
			for ln in docks.get("lanes"): segs.append([ln.a, ln.b])
		task = WorkerThreadPool.add_task(_run, false, "spike498 boxes")

	## true once the lists are in
	func done() -> bool:
		if task == -1: return true
		if not WorkerThreadPool.is_task_completed(task): return false
		WorkerThreadPool.wait_for_task_completion(task); task = -1
		return true

	func cancel() -> void:
		stop = true
		if task != -1: WorkerThreadPool.wait_for_task_completion(task); task = -1

	func _run() -> void:
		_real()
		if not stop and has_docks: _far()

	func _real() -> void:
		if not has_docks: real = boxes; return
		for b in boxes:
			if stop: return
			var bb := (b as AABB).abs()
			var c := bb.get_center()
			var ghost := false
			if bb.size.x < 45.0 and bb.size.z < 45.0 and bb.size.y < 25.0:
				for sg in segs:
					var a: Vector3 = sg[0]; var e: Vector3 = sg[1]
					var ab := Vector3(e.x - a.x, 0, e.z - a.z)
					var u := clampf(Vector3(c.x - a.x, 0, c.z - a.z).dot(ab) / ab.length_squared(), 0.0, 1.0)
					var on := a.lerp(e, u)
					if Vector2(c.x - on.x, c.z - on.z).length() < 6.0 and absf(c.y - on.y) < 14.0: ghost = true; break
			if not ghost: real.append(b)

	func _far() -> void:
		var seen := {}
		for sg in segs:
			var a: Vector3 = sg[0]; var b: Vector3 = sg[1]
			for bx in real:
				if stop: return
				var bb := (bx as AABB).abs()
				if bb.size.x < 2.0 or bb.size.z < 2.0 or bb.size.y < 2.0 or seen.has(bb): continue
				var c := bb.get_center()
				var ab := Vector3(b.x - a.x, 0, b.z - a.z)
				var u := clampf(Vector3(c.x - a.x, 0, c.z - a.z).dot(ab) / ab.length_squared(), 0.0, 1.0)
				var on := a.lerp(b, u)
				if Vector2(c.x - on.x, c.z - on.z).length() - bb.size.length() * 0.5 > 90.0: continue
				if on.y > bb.end.y + 30.0 or on.y < bb.position.y - 30.0: continue
				seen[bb] = true; far.append(bb)


## One step of the lift: every lifted lane's curve at rise `k`, built and baked on a worker thread and put in on the
## first frame it is ready (each curve is new, so nothing is shared while it is built).
class Step extends RefCounted:
	var lifts: Array
	var k := 0.0
	var out: Array = []         # [lane, curve, length]
	var task := -1

	static func curve(l: Dictionary, kk: float) -> Curve3D:
		var pts: Array = l.pts; var need: PackedFloat32Array = l.need
		var c2 := Curve3D.new(); c2.bake_interval = float(l.bi)
		for i in pts.size(): c2.add_point((pts[i] as Vector3) + Vector3(0, need[i] * kk, 0))
		c2.add_point((pts[0] as Vector3) + Vector3(0, need[0] * kk, 0))
		return c2

	func start(l: Array, kk: float) -> void:
		lifts = l; k = kk; out = []
		task = WorkerThreadPool.add_task(_run, true, "spike498 lift")

	func _run() -> void:
		for l in lifts:
			var c := curve(l, k)
			out.append([int(l.li), c, c.get_baked_length()])

	func busy() -> bool:
		if task == -1: return false
		if not WorkerThreadPool.is_task_completed(task): return true
		WorkerThreadPool.wait_for_task_completion(task); task = -1
		return false

	## the new curves in place, and each car at the same share of its lane
	func put(lanes: Array, cars: Array) -> void:
		var was := {}
		for o in out: was[o[0]] = [float(lanes[o[0]].len), float(o[2])]
		for c in cars:
			var w = was.get(int(c.lane))
			if w != null: c.d = fposmod(float(c.d), w[0]) / w[0] * w[1]
		for o in out:
			var ln: Dictionary = lanes[o[0]]
			ln.curve = o[1]; ln.len = o[2]
		out = []

	func cancel() -> void:
		if task != -1: WorkerThreadPool.wait_for_task_completion(task); task = -1


## L.find_children(pattern, cls, true, false) a slice a frame: step() till it is true, then `out` holds the same nodes in
## tree order. A piece added or freed meanwhile may be missed or gone, so callers test is_instance_valid.
class Walk extends RefCounted:
	const DEEP := 3             # this far down the tree the pieces are looked at one by one, below it in one go
	var out: Array = []
	var pattern: String
	var cls: String
	var _root: int
	var _st: Array = []         # [instance id, depth], the next one last
	var _done := false
	var _was: Array = []        # (--spike498-check)
	const O870 := preload("res://scripts/level/o870/o870.gd")
	var _no := -1               # the tick it was last sent away in

	func _init(L: Node, c: String, pat := "*") -> void:
		cls = c; pattern = pat; _root = L.get_instance_id()
		_push(L, 1)
		if load("res://scripts/level/spike498/spike498.gd").CHECK:
			for n in L.find_children(pattern, cls, true, false): _was.append(n.get_instance_id())

	func _push(n: Node, d: int) -> void:
		var ch := n.get_children(true)
		for i in range(ch.size() - 1, -1, -1): _st.append([ch[i].get_instance_id(), d])

	func step(us := SLICE_US) -> bool:
		if _done: return true
		if O870.not_yet(_no): _no = Engine.get_physics_frames(); return false      # o897: two shares a drawn frame, not eight
		var until := Time.get_ticks_usec() + us
		while not _st.is_empty():
			var e: Array = _st.pop_back()
			var n := instance_from_id(int(e[0])) as Node
			if n != null:
				if (cls == "" or n.is_class(cls)) and (pattern == "*" or String(n.name).match(pattern)): out.append(n)
				if n.get_child_count(true) > 0:
					if int(e[1]) < DEEP: _push(n, int(e[1]) + 1)
					else: out.append_array(n.find_children(pattern, cls, true, false))
			if Time.get_ticks_usec() >= until: return false
		_done = true
		var S = load("res://scripts/level/spike498/spike498.gd")      # (an inner class doesn't see the outer one's static vars)
		if S.CHECK:      # against the whole search of the frame the walk began in: what is still in the tree must be here
			var mine := {}
			for i in out.size(): if is_instance_valid(out[i]): mine[out[i].get_instance_id()] = i
			var miss := 0; var last := -1; var turned := 0; var all := 0
			for id in _was:
				var n := instance_from_id(id) as Node
				if n == null or not n.is_inside_tree(): continue
				all += 1
				var at: int = mine.get(id, -1)
				if at < 0: miss += 1; continue
				if at < last: turned += 1
				last = at
			S.check("search %s %s: %d of %d missed, %d out of order" % [cls, pattern, miss, all, turned], miss == 0)      # (out of order: pieces the batcher moved meanwhile; no caller needs the order)
		return true
