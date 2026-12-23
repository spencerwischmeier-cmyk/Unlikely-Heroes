extends "res://scripts/level/pop493/pop493.gd"
## vfix498: the pops left after vfix496, seen looking every way along the route (`--pop222-yaw`) and with Vesk walking it
## (`--pop222-walk`). PC tier, Forward+. `--no-vfix498` turns it off, `--no-vfix498-<haze|shuttle|ends|shown>` one part.
##
##   haze     the heat shimmer over the fires the chaos script put on the level itself: pop493's fade (it had the Chaos_* ones)
##   shuttle  the evacuation shuttle was cut off 144 m out while still 28 px tall. It is drawn all the way now (craft452
##            already scales it in and out at the ends of its flight). The flying cars' lamps get pop493's fade
##   ends     the Crane Yard's overhead chain crates and the sky ferry appeared and vanished whole at the ends of their
##            run: they fade over the last stretch of it
##   shown    people, bots, birds and flags that a script shows or makes once Vesk is near enough: 20 m off or more, they
##            fade in over SHOW s instead of appearing whole. Costs nothing between shows (visibility_changed)
##
## The fades use GeometryInstance3D.transparency (materials untouched). Forward+ only, like the rest of the pop passes.
const O610 := preload("res://scripts/level/o610/o610.gd")
const SHOW := 0.45
const NEAR := 20.0
const PARENTS := ["Life48", "Life70", "Life70Sky"]

var _fades := {}             # instance id of the shown node -> [seconds left, its pieces]
var _ends := {}              # instance id -> [last fade, its pieces]
var _yard: Node
var _life43: Node
var _scan := 0.0
var _part := {}
var n_hooked := 0
var n_shown := 0

func _on(p: String) -> bool:
	if not _part.has(p): _part[p] = not OS.get_cmdline_user_args().has("--no-vfix498-" + p)
	return _part[p]

func _ready() -> void:
	super()
	process_priority = 50      # after the scripts that move and show things

const O1020 := preload("res://scripts/level/o1020/o1020.gd")
var _jobs: Array = []       # o1020: what _look() found to go through: [what to do, its list, how far]
func _later(what: Callable, list: Array, of := func(x): return x) -> void:
	if not O1020.ON:
		for x in list: what.call(of.call(x))
	elif not _jobs.any(func(j): return is_same(j[1], list)): _jobs.append([what, list, 0, of])

var _kids := -1
var _chaos: Array = []

func _some(n: int) -> void:
	while n > 0 and not _jobs.is_empty():
		var j: Array = _jobs[0]
		if j[2] >= j[1].size(): _jobs.pop_front(); continue
		(j[0] as Callable).call(j[3].call(j[1][j[2]])); j[2] += 1; n -= 1

func _process(dt: float) -> void:
	_t += dt
	if not _jobs.is_empty(): _some(24)
	_scan -= dt
	if _scan <= 0.0 and _t > 5.0:
		_scan = 2.0
		_look()
	if _on("ends"): _run_ends()
	for id in _fades.keys():
		var f: Array = _fades[id]
		f[0] -= dt
		var k := clampf(f[0] / SHOW, 0.0, 1.0)
		_see(f[1], k)
		if k <= 0.0: _fades.erase(id)

## pieces the level adds late (people come in over the first seconds, the shuttle with the panic)
func _look() -> void:
	if _on("haze"):
		if not O1020.ON or _kids != L.get_child_count():      # (o1020: the level's children are asked for their script when there are new ones)
			_kids = L.get_child_count()
			_chaos = L.get_children().filter(func(c): return c.get_script() and String(c.get_script().resource_path).ends_with("layout/chaos.gd"))
		for c in _chaos:
			if is_instance_valid(c):
				_later(func(h): if is_instance_valid(h) and h is GeometryInstance3D: _fade(h), c.get_children())
	var panic := L.get_node_or_null("Panic")
	if _on("shuttle") and panic:
		var ev := panic.get_node_or_null("Evac")
		var ship := ev.get("ship") as Node3D if ev else null
		if ship and not ship.has_meta(&"vfix498"):
			ship.set_meta(&"vfix498", true)
			for g in _pieces(ship): g.visibility_range_end = 0.0
		var tr := panic.get_node_or_null("Traffic")
		if tr and not tr.has_meta(&"vfix498_lamps"):      # the flying cars' lamps, cut off at 144 m
			tr.set_meta(&"vfix498_lamps", true)
			for g in tr.find_children("*", "MeshInstance3D", true, false): _fade(g)
	if _on("shown"):
		for nm in PARENTS:
			var p := L.get_node_or_null(nm)
			if p == null: continue
			for key in ["items", "gulls"]:
				var a = p.get(key)
				if a is Array:
					_later(_hook, a, func(it): return it.n)
			var fl = p.get("flags")
			if fl is Array:
				_later(_hook, fl)
		var crowd := panic.get_node_or_null("Crowd") if panic else null
		if crowd and crowd.get("people") is Array:
			_later(_hook, crowd.people, func(q): return q.node)
	if _life43 == null:
		_life43 = L.get_node_or_null("Life43")
		if _life43 and _on("shown"): _life43.child_entered_tree.connect(_made)
	if _yard == null: _yard = preload("res://scripts/level/o1051/o1051.gd").named(L, "YardLife")      # o1051

func _hook(n) -> void:
	if not is_instance_valid(n) or n.has_meta(&"vfix498"): return
	n.set_meta(&"vfix498", true)
	n.visibility_changed.connect(_shown.bind(n))
	n_hooked += 1

func _made(n: Node) -> void:
	if n is Node3D:
		n.set_meta(&"vfix498", true)
		_shown.call_deferred(n)      # once its pieces are in and it stands in its place

func _shown(n: Node3D) -> void:
	if not is_instance_valid(n) or not n.is_inside_tree(): return
	var id := n.get_instance_id()
	if not n.is_visible_in_tree():
		if _fades.has(id): _see(_fades[id][1], 0.0); _fades.erase(id)
		return
	if _t < 12.0: return      # the level is still coming up behind the title or the load
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to(n.global_position) < NEAR: return
	var ps := _pieces(n)
	_see(ps, 1.0)
	_fades[id] = [SHOW, ps]
	n_shown += 1

func _pieces(n: Node) -> Array:
	var r := n.find_children("*", "MeshInstance3D", true, false)
	r.append_array(n.find_children("*", "MultiMeshInstance3D", true, false))
	if n is GeometryInstance3D: r.append(n)
	return r

func _see(ps: Array, k: float) -> void:
	for g in ps:
		if is_instance_valid(g): (g as GeometryInstance3D).transparency = k

func _run_ends() -> void:
	if O610.ON: _run_ends2(); return
	if is_instance_valid(_yard):
		for ch in _yard.chains:
			for h in ch.hooks:
				var len_: float = (ch.a as Vector3).distance_to(ch.b)
				var u: float = (h.position as Vector3).distance_to(ch.a) / len_
				_end(h, smoothstep(0.02, 0.07, u) * (1.0 - smoothstep(0.93, 0.98, u)))
	if is_instance_valid(_life43):
		for g in _life43.groups:
			if g.root == null or String(g.d.k) != "ferry" or not g.p.has("ship"): continue
			var s: float = g.p.ph      # 16 s in, 30 s moored, 16 s out (life/life.gd _t_ferry)
			_end(g.p.ship, smoothstep(0.0, 1.5, s) * (1.0 - smoothstep(60.5, 62.0, s)))

## o610: the same, but a hook well inside its run sleeps until it could be near an end (26 s a run, yard/yard_life.gd: half the
## time left, 2 s at most), and the ferries are picked out once
var _hooks := []            # [hook, a, run's length, sleep]
var _hooks_of := 0
var _woke736 := 0
var _ferries := []
var _ferries_n := -1
func _run_ends2() -> void:
	var dt := get_process_delta_time()
	if is_instance_valid(_yard):
		if _hooks_of != _yard.get_instance_id() or _hooks.is_empty():
			_hooks_of = _yard.get_instance_id(); _hooks.clear()
			for ch in _yard.chains:
				for h in ch.hooks: _hooks.append([h, ch.a, (ch.a as Vector3).distance_to(ch.b), 0.0])
		var woke: int = _yard._r_chains.wakes      # o736: the chain stood still out of the picture and has caught up: look at every hook again
		if woke != _woke736:
			_woke736 = woke
			for e in _hooks: e[3] = 0.0
		for e in _hooks:
			if e[3] > 0.0:
				e[3] -= dt
				if e[3] > 0.0:
					if O610.CHECK: O610.count("ends", _there(e) == 1.0)
					continue
			var u: float = (e[0].position as Vector3).distance_to(e[1]) / e[2]
			_end(e[0], smoothstep(0.02, 0.07, u) * (1.0 - smoothstep(0.93, 0.98, u)))
			if u > 0.08 and u < 0.92: e[3] = minf((0.93 - u) * 13.0, 2.0)
	if is_instance_valid(_life43):
		var gs: Array = _life43.groups
		if gs.size() != _ferries_n: _ferries_n = gs.size(); _ferries = gs.filter(func(g): return String(g.d.k) == "ferry")
		for g in _ferries:
			if g.root == null or not g.p.has("ship"): continue
			var s: float = g.p.ph
			_end(g.p.ship, smoothstep(0.0, 1.5, s) * (1.0 - smoothstep(60.5, 62.0, s)))

func _there(e: Array) -> float:
	var u: float = (e[0].position as Vector3).distance_to(e[1]) / e[2]
	return smoothstep(0.02, 0.07, u) * (1.0 - smoothstep(0.93, 0.98, u))

## how much of the node is there: 0 none, 1 all of it
func _end(n: Node3D, there: float) -> void:
	var id := n.get_instance_id()
	if not _ends.has(id):
		_ends[id] = [1.0, []]
		n.set_meta(&"vfix498", true)
	var e: Array = _ends[id]
	if is_equal_approx(e[0], there): return
	if e[0] >= 1.0: e[1] = _pieces(n)      # (vis190 and others may have changed its pieces since)
	e[0] = there
	_see(e[1], 1.0 - there)
