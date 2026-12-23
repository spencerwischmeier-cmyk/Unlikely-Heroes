extends Node
## sky208: calmer sky traffic. Watching the airships, sky cars, blimp and gulls from the main viewpoints showed
##   - the far airship lanes (docks/sky.gd) and the sky cars and blimp (life70_extras) snapping from one lane end back to
##     the other, and the cars and gulls popping in and out at their 150 m / 90 m show distance,
##   - the airships of the routes (route_life.gd) circling straight through the far towers, the vista islands and each other,
##   - the lanes passing through vista islands, the docks' moored ship and (sky cars) over-roof buildings and masts.
## Nothing new is added; the movers keep their own scripts. This node runs after them each drawn frame and only adjusts
##   - far lanes and orbits: the path is bent sideways round solid things (computed once, a few hundred points per lane),
##   - sky cars / blimp: lifted just enough to clear what they fly over (a smooth hump, computed once),
##   - ships, cars and gulls shrink to nothing over the last 40 m of a lane / the last 30 m of their show distance
##     instead of popping.
## Cost: one box gather spread over frames at start (a few thousand boxes) and a handful of writes per frame.
## `--no-sky208` leaves it all out. `--sky208-log` prints what it changed.
static func on() -> bool: return not OS.get_cmdline_user_args().has("--no-sky208")

var L: Node3D
var boxes: Array = []        # AABB: solid things the traffic must keep clear of
var big: Array = []          # AABB of the skyline (towers, districts): kept apart from boxes for the cheap near test
var stats := { boxes = 0, lanes = 0, ships = 0, cars = 0, bent = 0, lifted = 0, ready = false }
var _t := 0.0
var _step := 0
var _nodes: Array = []
var _ni := 0
var _skip: Array = []
var _log := OS.get_cmdline_user_args().has("--sky208-log")
var _A: Node = null          # DocksAnim
var _lanes: Array = []       # { ln: Dictionary, pts: PackedVector3Array, cum: PackedFloat32Array, len: float, d0: float }
var _orbits: Array = []      # { sp: Array, dr: PackedFloat32Array }
var _l70: Node = null
var _cars: Array = []        # { c: Dictionary, lift: PackedFloat32Array, step: float }
var _gulls_done := false
const N_ORB := 144
const L764 := preload("res://scripts/level/l764/l764.gd")
const H241 := preload("res://scripts/level/hitch241/hitch241.gd")   # hitch241: detours spread over frames

func _ready() -> void:
	process_priority = 10

# ------------------------------------------------------------------ obstacles
func _gather_prepare() -> void:
	for nm in ["Panic", "Life70Sky", "DocksAnim", "PlazaLife", "RouteLife", "WayfindCues"]:
		var x := L.find_child(nm, true, false)
		if x: _skip.append(x)
	_nodes = L.find_children("*", "VisualInstance3D", true, false)
	_ni = 0

## spike435: _gather_prepare's six name searches and its whole-level find_children as one walk, a slice a frame: the
## same VisualInstance3D list in the same (pre-)order, and for each name the first match in find_child's order
const S435 := preload("res://scripts/level/spike435/spike435.gd")
const SKIP_NAMES := ["Panic", "Life70Sky", "DocksAnim", "PlazaLife", "RouteLife", "WayfindCues"]
var _gw: RefCounted = null
var _gw_ids: Array = []
var _gw_first := {}          # name -> instance id
var _gw_snap: Array = []     # (--spike435-check: the old search, taken when the walk begins)
func _gather_walk() -> bool:
	if _gw == null:
		_gw = S435.Walk.new(L); _gw_ids = []; _gw_first = {}
		if S435.CHECK: _gw_snap = L.find_children("*", "VisualInstance3D", true, false).map(func(x): return x.get_instance_id())
	var visit := func(n: Node):
		if n is VisualInstance3D: _gw_ids.append(n.get_instance_id())
		if _gw_first.size() < SKIP_NAMES.size():
			var nm := String(n.name)
			if nm in SKIP_NAMES and not _gw_first.has(nm): _gw_first[nm] = n.get_instance_id()
	if not _gw.step(Time.get_ticks_usec() + S435.SLICE_US, visit): return false
	_gw = null
	for nm in SKIP_NAMES:
		var x = instance_from_id(int(_gw_first.get(nm, 0))) if _gw_first.has(nm) else null
		if x != null and is_instance_valid(x) and (x as Node).is_inside_tree(): _skip.append(x)
	_nodes = _gw_ids      # (instance ids: _gather_chunk takes each as it comes to it)
	_ni = 0
	if S435.CHECK:
		var old_skip: Array = []
		for nm in SKIP_NAMES:
			var x := L.find_child(nm, true, false)
			if x: old_skip.append(x)
		S435.check("sky208 skip", old_skip == _skip, "%d vs %d" % [_skip.size(), old_skip.size()])
		S435.compare("sky208 nodes", _gw_ids, _gw_snap)
	_gw_hosts = _gw_first.duplicate()
	_gw_ids = []; _gw_first = {}
	return true

## spike435: _index() a slice a frame (the same cells, filled in the same order)
var _ix := -1
func _index_more() -> bool:
	if _ix < 0: _grid.clear(); _ix = 0
	var until := Time.get_ticks_usec() + S435.SLICE_US
	while _ix < boxes.size():
		var bb: AABB = boxes[_ix]
		for cx in range(int(floorf(bb.position.x / CELL)), int(floorf(bb.end.x / CELL)) + 1):
			for cz in range(int(floorf(bb.position.z / CELL)), int(floorf(bb.end.z / CELL)) + 1):
				var k := Vector2i(cx, cz)
				if not _grid.has(k): _grid[k] = []
				_grid[k].append(_ix)
		_ix += 1
		if _ix % 64 == 0 and Time.get_ticks_usec() >= until: return false
	if S435.CHECK:
		var mine := _grid.duplicate(true); _index()
		S435.check("sky208 grid", mine == _grid, "%d cells" % mine.size())
	return true

## spike435: DocksAnim and RouteLife were found by name again over the whole level; the walk above already found each
## name's first match (find_child's order): it is used while it is still in the level under that name
var _gw_hosts := {}          # name -> instance id (kept after the walk)
func _named(nm: String) -> Node:
	if S435.ON and _gw_hosts.has(nm):
		var x = instance_from_id(int(_gw_hosts[nm]))
		if x != null and is_instance_valid(x) and (x as Node).is_inside_tree() and String((x as Node).name) == nm and L.is_ancestor_of(x):
			if S435.CHECK: S435.check("sky208 " + nm, L.find_child(nm, true, false) == x)
			return x
	return L.find_child(nm, true, false)

func _gather_chunk() -> bool:
	var end := mini(_ni + 700, _nodes.size())
	var until := Time.get_ticks_usec() + S435.SLICE_US
	for i in range(_ni, end):
		if S435.ON and i > _ni and i % 16 == 0 and Time.get_ticks_usec() >= until: end = i; break   # spike435: also stop when 2.5 ms are spent
		var n = _nodes[i]
		if n is int: n = instance_from_id(n)      # spike435: the walk's list is of instance ids
		if not is_instance_valid(n) or preload("res://scripts/level/fix498/fix498.gd").gone(n) or not (n as Node3D).is_visible_in_tree(): continue
		if n is MeshInstance3D:
			var m := n as MeshInstance3D
			if m.mesh == null or m.material_override is ShaderMaterial or m.mesh is QuadMesh: continue
			if _skipped(m): continue
			var b: AABB = m.global_transform * m.get_aabb()
			_add(b, String(m.name) + String(m.get_parent().name))
		elif n is MultiMeshInstance3D:
			var mm := (n as MultiMeshInstance3D).multimesh
			if mm == null or mm.mesh == null or mm.mesh is QuadMesh or mm.mesh is ArrayMesh or mm.instance_count > 400: continue
			if L764.ON and String(n.name) == "Atmos510Beams": continue      # l764: light, not a wall (all traffic went over the searchlights, 250 m up)
			if _skipped(n): continue
			var ab: AABB = mm.mesh.get_aabb()
			for k in mm.instance_count:
				_add((n as Node3D).global_transform * mm.get_instance_transform(k) * ab, "mm", true)
	_ni = end
	if _ni < _nodes.size(): return false
	if L764.ON:      # l764: the domes (an ArrayMesh since dome541) and the lighthouses (a shader of their own) are solid too
		var sw := L.get_node_or_null("SkyWorld")
		if sw:
			for t: Transform3D in sw.get_meta("l764_solid", []): boxes.append(t * AABB(-Vector3.ONE, Vector3.ONE * 2.0))
	return true

func _skipped(n: Node) -> bool:
	for s in _skip:
		if is_instance_valid(s) and s.is_ancestor_of(n): return true
	return false

func _add(b: AABB, nm: String, skyline := false) -> void:
	if maxf(b.size.x, b.size.z) < 1.5 or b.size.y < 0.6: return
	if b.size.x > 400.0 or b.size.z > 400.0: return
	if b.size.y > 25.0 and (b.size.x > 60.0 or b.size.z > 60.0) and not skyline: return   # sparse wire networks
	if nm.contains("cable") or nm.contains("Cable") or nm.contains("wire"): return
	boxes.append(b)

# ------------------------------------------------------------------ push helpers
const CELL := 40.0
var _grid := {}

func _index() -> void:
	_grid.clear()
	for i in boxes.size():
		var bb: AABB = boxes[i]
		for cx in range(int(floorf(bb.position.x / CELL)), int(floorf(bb.end.x / CELL)) + 1):
			for cz in range(int(floorf(bb.position.z / CELL)), int(floorf(bb.end.z / CELL)) + 1):
				var k := Vector2i(cx, cz)
				if not _grid.has(k): _grid[k] = []
				_grid[k].append(i)

## is a ship of half-size `rad` (xz) and `hh` (y) centred at p inside any solid box?
func _blocked(p: Vector3, rad: float, hh: float) -> bool:
	for cx in range(int(floorf((p.x - rad) / CELL)), int(floorf((p.x + rad) / CELL)) + 1):
		for cz in range(int(floorf((p.z - rad) / CELL)), int(floorf((p.z + rad) / CELL)) + 1):
			var l = _grid.get(Vector2i(cx, cz))
			if l == null: continue
			for i in l:
				var bb: AABB = boxes[i]
				if p.y + hh < bb.position.y or p.y - hh > bb.end.y: continue
				if p.x + rad < bb.position.x or p.x - rad > bb.end.x or p.z + rad < bb.position.z or p.z - rad > bb.end.z: continue
				return true
	return false

## cheapest sideways offsets along a path: per sample a row of candidate offsets, blocked ones cost a lot, big jumps between
## neighbours cost more (a tidy detour instead of a zig-zag). `blocked.call(i, off)` -> bool. Offsets of the first and last
## sample are pinned to 0 (those ends are hidden by the fade).
func _dp(n: int, K: int, step: float, blocked: Callable, pin := true, wrap := false) -> PackedFloat32Array:
	var tot := n * 3 if wrap else n
	var cost: Array = []; var from: Array = []
	for i in tot:
		if H241.busy(): await H241.wait()
		var row := PackedFloat32Array(); row.resize(K); var fr := PackedInt32Array(); fr.resize(K)
		for k in K:
			var off := (k - K / 2) * step
			var c := absf(off) * 0.04
			if (not pin or (i > 0 and i < tot - 1)) and blocked.call(i % n, off): c += 400.0
			elif pin and (i == 0 or i == tot - 1) and k != K / 2: c += 1e6
			if i > 0:
				var best := 1e18; var bj := 0
				for j in K:
					var v: float = (cost[i - 1] as PackedFloat32Array)[j] + (off - (j - K / 2) * step) * (off - (j - K / 2) * step) * 0.02
					if v < best: best = v; bj = j
				c += best; fr[k] = bj
			row[k] = c
		cost.append(row); from.append(fr)
	var kk := 0; var bv := 1e18
	for k in K:
		if cost[tot - 1][k] < bv: bv = cost[tot - 1][k]; kk = k
	var out := PackedFloat32Array(); out.resize(tot)
	for i in range(tot - 1, -1, -1):
		out[i] = (kk - K / 2) * step
		kk = from[i][kk]
	if wrap: return out.slice(n, n * 2)
	return out

func _hump(p: Vector3, rad: float) -> float:
	var top := -1e9
	for b in boxes:
		var bb: AABB = b
		if p.x < bb.position.x - rad or p.x > bb.end.x + rad or p.z < bb.position.z - rad or p.z > bb.end.z + rad: continue
		top = maxf(top, bb.end.y)
	return top

# ------------------------------------------------------------------ build the paths
func _build_lanes() -> void:
	_A = _named("DocksAnim")
	if _A == null: return
	var cache := {}   # lanes with the same ends share one detour, sized for their biggest ship
	for ln in _A.lanes:
		var key := str(ln.a) + str(ln.b)
		var sz := _ship_size(ln.node)
		if not cache.has(key): cache[key] = { rad = 0.0, hh = 0.0, offs = null }
		cache[key].rad = maxf(cache[key].rad, maxf(sz.x, sz.z) * 0.5 + 3.0)
		cache[key].hh = maxf(cache[key].hh, sz.y * 0.5 + 3.5)
	for ln in _A.lanes:
		var a: Vector3 = ln.a; var b: Vector3 = ln.b
		var ent: Dictionary = cache[str(a) + str(b)]
		var len := a.distance_to(b)
		var n := int(len / 10.0) + 1
		var d := (b - a); var nrm := Vector3(-d.z, 0, d.x).normalized()
		if ent.offs == null:
			var rad: float = ent.rad; var hh: float = ent.hh
			ent.offs = await _dp(n + 1, 31, 8.0, func(i: int, off: float) -> bool: return _blocked(a.lerp(b, float(i) / n) + nrm * off, rad, hh))
		var pts := PackedVector3Array(); var cum := PackedFloat32Array(); var acc := 0.0
		var any := false
		for i in n + 1:
			var q: Vector3 = a.lerp(b, float(i) / n) + nrm * ent.offs[i]
			if absf(ent.offs[i]) > 0.5: any = true
			if i > 0: acc += q.distance_to(pts[i - 1])
			pts.append(q); cum.append(acc)
		_lanes.append({ ln = ln, pts = pts, cum = cum, len = acc, d0 = atan2(b.x - a.x, b.z - a.z) })
		if any: stats.bent += 1
	stats.lanes = _lanes.size()

func _ship_size(n: Node3D) -> Vector3:
	var box := AABB(); var first := true
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		var b: AABB = m.global_transform * m.get_aabb()
		box = b if first else box.merge(b); first = false
	return box.size if not first else Vector3(10, 6, 10)

func _build_orbits() -> void:
	var R := _named("RouteLife")
	if R == null: return
	for sp in R.ships:
		var c: Vector3 = sp[1]; var r: float = sp[2]; var y: float = sp[3]
		var off: PackedFloat32Array = await _dp(N_ORB, 25, 6.0, func(i: int, o: float) -> bool:
			var a := TAU * i / N_ORB
			return _blocked(Vector3(c.x + cos(a) * (r + o), y, c.z + sin(a) * (r + o)), 13.0, 7.0), false, true)
		_orbits.append({ sp = sp, dr = off })
		for v in off:
			if absf(v) > 2.0: stats.bent += 1; break
	stats.ships = _orbits.size()

func _find_l70() -> bool:
	for c in L.get_children():
		if c.get("cars") != null and c.get("gulls") != null and c.get("flags") != null:
			_l70 = c
			return not (c.cars as Array).is_empty() or (c.get("_step") != null and c._step >= 3)
	return false

func _build_cars() -> void:
	for c in _l70.cars:
		var a: Vector3 = c.a; var b: Vector3 = c.b
		var len := a.distance_to(b)
		var n := int(len / 4.0) + 1
		var rad := 9.0 if c.sp < 5.0 else 3.5   # the blimp is long
		var lift := PackedFloat32Array(); lift.resize(n + 1)
		for i in n + 1:
			if H241.busy(): await H241.wait()
			var p := a.lerp(b, float(i) / n)
			var top := _hump(p, rad)
			lift[i] = clampf(top + 3.5 - p.y, 0.0, 12.0) if top > p.y - 6.0 else 0.0
		# a smooth hump: wide running max, then a few blurs
		var w := 8
		var mx := lift.duplicate()
		for i in n + 1:
			var m := 0.0
			for k in range(maxi(0, i - w), mini(n, i + w) + 1): m = maxf(m, lift[k])
			mx[i] = m
		for it in 4:
			var sm := mx.duplicate()
			for i in range(1, n): sm[i] = mx[i] * 0.5 + (mx[i - 1] + mx[i + 1]) * 0.25
			mx = sm
		var any := false
		for v in mx: if v > 0.3: any = true
		if any: stats.lifted += 1
		_cars.append({ c = c, lift = mx, step = len / n, len = len })
	stats.cars = _cars.size()

# ------------------------------------------------------------------ per frame
func _process(dt: float) -> void:
	if not stats.ready:
		_t += dt
		if _t < 3.0: return
		if L == null: L = Game.level
		if L == null: return
		match _step:
			0:
				if not S435.ON: _gather_prepare(); _step = 1
				elif _gather_walk(): _step = 1      # spike435: a slice a frame
			1: if _gather_chunk(): _step = 2
			2:
				if S435.ON and not _index_more(): return      # spike435: the grid a slice a frame
				stats.boxes = boxes.size()
				if not S435.ON: _index()
				_step = 9; await _build_lanes(); await _build_orbits(); _step = 3
			3:
				if _find_l70(): _step = 9; await _build_cars(); _step = 4
				else: _t = 2.0
			4:
				stats.ready = true
				_nodes.clear()
				if _log: print("[sky208] ", stats)
		return
	_dock_lanes()
	_orbit_ships()
	_sky_cars()
	_gulls()

func _fade(n: Node3D, f: float) -> void:
	if f < 0.02:
		if n.visible: n.visible = false
		return
	if not n.visible: n.visible = true
	n.scale = Vector3.ONE * f

func _dock_lanes() -> void:
	var tt: float = _A.t if _A else 0.0
	for e in _lanes:
		var ln: Dictionary = e.ln
		var s: float = clampf(ln.u, 0.0, 1.0) * e.len
		var pts: PackedVector3Array = e.pts; var cum: PackedFloat32Array = e.cum
		var i := 1
		while i < cum.size() - 1 and cum[i] < s: i += 1
		var seg := maxf(cum[i] - cum[i - 1], 0.001)
		var k := clampf((s - cum[i - 1]) / seg, 0.0, 1.0)
		var p: Vector3 = pts[i - 1].lerp(pts[i], k)
		p.y += sin(tt * 0.4 + ln.bob) * 1.5
		var tg: Vector3 = pts[i] - pts[i - 1]
		var n: Node3D = ln.node
		n.position = p
		n.rotation.y = lerp_angle(n.rotation.y, atan2(tg.x, tg.z) - e.d0, preload("res://scripts/level/fps338/fps338.gd").w(0.1, get_process_delta_time()))   # fps338
		_fade(n, smoothstep(0.0, 45.0, s) * smoothstep(0.0, 45.0, e.len - s))

func _orbit_ships() -> void:
	for e in _orbits:
		var sp: Array = e.sp
		var node: Node3D = sp[0]
		var a: float = fposmod(float(sp[5]) + _R_t() * float(sp[4]), TAU)
		var f := a / TAU * N_ORB
		var i := int(f) % N_ORB; var k := f - floorf(f)
		var dr: float = lerpf(e.dr[i], e.dr[(i + 1) % N_ORB], k)
		var c: Vector3 = sp[1]; var r: float = float(sp[2]) + dr
		var y := node.position.y
		var p := Vector3(c.x + cos(a) * r, y, c.z + sin(a) * r)
		var a2 := a + 0.01 * signf(float(sp[4]))
		var f2 := fposmod(a2, TAU) / TAU * N_ORB
		var j := int(f2) % N_ORB
		var r2: float = float(sp[2]) + lerpf(e.dr[j], e.dr[(j + 1) % N_ORB], f2 - floorf(f2))
		var p2 := Vector3(c.x + cos(a2) * r2, y, c.z + sin(a2) * r2)
		node.position = p
		node.rotation.y = atan2(p2.x - p.x, p2.z - p.z)

var _R: Node = null
func _R_t() -> float:
	if _R == null or not is_instance_valid(_R): _R = _named("RouteLife")
	return _R.t if _R else 0.0

func _sky_cars() -> void:
	var pl: Node3D = Game.player
	if pl == null or not is_instance_valid(pl): return
	var pp := pl.global_position
	for e in _cars:
		var c: Dictionary = e.c
		var n: Node3D = c.n
		if not n.visible: continue
		var u: float = clampf(c.u, 0.0, 1.0)
		var lf := lift_at(e, u)
		var s: float = u * e.len
		var ends := smoothstep(0.0, 30.0, s) * smoothstep(0.0, 30.0, e.len - s)
		var d := Vector2(n.position.x - pp.x, n.position.z - pp.z).length()
		var near := smoothstep(150.0, 120.0, d)
		n.position.y += lf
		n.scale = Vector3.ONE * clampf(ends * near, 0.001, 1.0)
		if ends * near < 0.02 and n.visible: n.visible = false

func lift_at(e: Dictionary, u: float) -> float:
	var f: float = u * (e.lift.size() - 1)
	var i := mini(int(f), e.lift.size() - 2)
	return lerpf(e.lift[i], e.lift[i + 1], f - i)

func _gulls() -> void:
	var pl: Node3D = Game.player
	if pl == null or _l70 == null: return
	var pp := pl.global_position
	for g in _l70.gulls:
		var n: Node3D = g.n
		if not n.visible: continue
		var c: Vector3 = g.c
		var d := Vector2(c.x - pp.x, c.z - pp.z).length()
		var f := smoothstep(90.0, 66.0, d)
		n.scale = Vector3.ONE * clampf(f, 0.001, 1.0)
