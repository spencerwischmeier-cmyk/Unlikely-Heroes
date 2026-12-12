extends RefCounted
## phys303: physics-tick cost. The engine side is small (Jolt step 0.2-0.3 ms a tick, no Area3D in level 1, no static
## body moves, 21-46 space queries a tick costing 0.15-0.23 ms); the physics tick is mostly script callbacks.
## The fixes here skip work whose result nobody can see or use. `--no-phys303` turns them off.
static var ON := not OS.get_cmdline_user_args().has("--no-phys303")
## `--phys303-check`: every skipped test is also run the old way and a different answer counted (printed at exit by
## the logger): checks / misses.
static var CHECK := OS.get_cmdline_user_args().has("--phys303-check")
static var checks := 0
static var misses := 0

## Squared distance past which nothing under `n` is drawn (its meshes' visibility_range_end, +3 m for the AABB
## centre); INF when any mesh has no end. Re-read every ~5 s (pc126 / pop222 widen ranges after the build).
static func draw_r2(n: Node3D, e: Dictionary) -> float:
	var f := Engine.get_physics_frames()
	if e.has("p303_r2") and f - int(e.get("p303_f", 0)) < 600: return e.p303_r2
	var r := 0.0
	var all: Array = n.find_children("*", "GeometryInstance3D", true, false)
	if n is GeometryInstance3D: all.append(n)
	for g in all:
		var end: float = (g as GeometryInstance3D).visibility_range_end
		if end <= 0.0: r = INF; break
		r = maxf(r, end + 3.0)
	if all.is_empty(): r = INF
	e.p303_r2 = r * r if r != INF else INF
	e.p303_f = f
	return e.p303_r2

## The nodes under `L` that pass `test`, kept from one walk plus the tree's node_added (new nodes are tested when
## next asked, so a name set after add_child counts). Same set as `L.find_children(...)` filtered by `test`;
## the order can differ (later nodes at the end). With CHECK, every 20th ask is compared with a fresh walk.
## `release(key)` when done asking (stops collecting new nodes).
static var _kept := {}       # key -> {root, list, has, pending, asks, conn}
static func kept(L: Node, key: String, test: Callable) -> Array:
	var e: Dictionary = _kept.get(key, {})
	if e.is_empty() or not is_instance_valid(e.root) or e.root != L:
		release(key)
		e = {root = L, list = [], has = {}, pending = [], asks = 0, conn = Callable()}
		for n in L.find_children("*", "Node", true, false):
			if test.call(n): e.list.append(n); e.has[n.get_instance_id()] = true
		_kept[key] = e
		var pend: Array = e.pending
		e.conn = func(n: Node): pend.append(n)
		if L.get_tree(): L.get_tree().node_added.connect(e.conn)
	var pending: Array = e.pending
	if not pending.is_empty():
		for n in pending:
			if is_instance_valid(n) and not e.has.has(n.get_instance_id()) and n.is_inside_tree() and L.is_ancestor_of(n) and test.call(n):
				e.list.append(n); e.has[n.get_instance_id()] = true
		pending.clear()
	var lst: Array = e.list
	if lst.any(func(n): return not is_instance_valid(n) or not n.is_inside_tree() or not L.is_ancestor_of(n)):
		e.list = lst.filter(func(n): return is_instance_valid(n) and n.is_inside_tree() and L.is_ancestor_of(n))
		e.has = {}
		for n in e.list: e.has[n.get_instance_id()] = true
	e.asks = int(e.asks) + 1
	if CHECK and int(e.asks) % 20 == 1:
		var fresh: Array = L.find_children("*", "Node", true, false).filter(test)
		checks += 1
		if fresh.size() != (e.list as Array).size() or fresh.any(func(n): return not e.has.has(n.get_instance_id())):
			misses += 1; print("[phys303] kept list %s differs: tree %d, kept %d" % [key, fresh.size(), (e.list as Array).size()])
	return e.list

static func release(key: String) -> void:
	var e: Dictionary = _kept.get(key, {})
	if e.is_empty(): return
	if is_instance_valid(e.root) and e.root.get_tree() and e.root.get_tree().node_added.is_connected(e.conn): e.root.get_tree().node_added.disconnect(e.conn)
	_kept.erase(key)
