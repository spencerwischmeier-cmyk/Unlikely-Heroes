extends Node
## clean106 z-fight pass. After the level has settled it looks at every visible axis-aligned MeshInstance3D and finds
## pairs with a coincident, same-facing face (within 2 mm) whose footprints overlap by more than 1 cm: those flicker
## ("z-fight") when their materials differ. The smaller piece (a trim strip, a decal, a rail cap) is nudged 6 mm out
## along that face, which is invisible but ends the flicker. Pairs that use the same look (same colour/texture) are
## left alone, as are rotated meshes, pooled life nodes and hazard visuals. No new geometry, no per-frame cost
## (one pass, ~3 s in, then the node frees itself).
##   --no-clean106        leave it out
##   --clean106-scan      also print every pair found (and what was nudged), then quit (headless audit tool)
const H241 := preload("res://scripts/level/hitch241/hitch241.gd")   # hitch241: pairing spread over frames
const P496 := preload("res://scripts/level/perf496/perf496.gd")
const TOL := 0.002
const MIN_OV := 0.01
const NUDGE := 0.006
const WAIT := 90
var scan_only := false
var _f := 0
var _stack: Array = []
var _items: Array = []
var _total := 0

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-clean106")

static func install(L: Node) -> void:
	var scan := OS.get_cmdline_user_args().has("--clean106-scan")
	if not on() and not scan: return
	var n := new(); n.name = "Clean106Z"; n.scan_only = scan
	L.add_child(n)

func _process(_dt: float) -> void:
	if not P496.LOG: _work(); return
	var what := "clean106 pairs" if _pairing or _sort_task != -1 else "clean106 walk"
	var t0 := Time.get_ticks_usec(); _work(); P496.spent(what, t0)

func _work() -> void:
	if _sort_task != -1:      # spike438: the sort on a worker thread; pairing starts once it is done
		if not WorkerThreadPool.is_task_completed(_sort_task): return
		WorkerThreadPool.wait_for_task_completion(_sort_task); _sort_task = -1
		if S438.CHECK: S438.check("clean106 order", _items == _chk_items, "%d pieces" % _items.size()); _chk_items = []
		_pairing = true
	if _pairing:
		if P496.THREAD: _step496()
		else: _step()
		return
	_f += 1
	if _f < WAIT: return
	if _stack.is_empty() and _f == WAIT: _stack.append(get_tree().root)
	# walk the tree a slice per frame (no hitch), then pair up in one go
	var budget := 1500
	var until := Time.get_ticks_usec() + S438.SLICE_US
	while budget > 0 and not _stack.is_empty():
		if S438.ON and budget < 1500 and Time.get_ticks_usec() >= until: break     # spike438: also stop when 2.5 ms are spent
		budget -= 1
		var v: Variant = _stack.pop_back()
		if not is_instance_valid(v): continue
		var n: Node = v
		for c in n.get_children(): _stack.append(c)
		if not (n is MeshInstance3D): continue
		var mi := n as MeshInstance3D
		if not mi.is_visible_in_tree() or mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
		_total += 1
		var f := _faces(mi)
		if f.is_empty() or _skip(str(mi.get_path())): continue
		_items.append({"mi": mi, "f": f, "x": f[0].lo.x})
	if not _stack.is_empty(): return
	set_process(false)
	_items = _items.filter(func(it): return is_instance_valid(it.mi))
	if W419.ON and S438.ON:   # spike438: the same sort (1,700-1,900 pieces, a script comparator: 15-18 ms) off the main thread
		if S438.CHECK:
			_chk_items = _items.duplicate(); _chk_items.sort_custom(func(a, b): return a.x < b.x)
		var items := _items
		var near := _near
		_sort_task = WorkerThreadPool.add_task(func():
			items.sort_custom(func(a, b): return a.x < b.x)
			if P496.THREAD: near.append(_near496(items)), false, "clean106 sort")
		set_process(true)
		return
	if W419.ON:   # warn419: the pairing as steps of this node's _process, not a chain of static coroutines
		_items.sort_custom(func(a, b): return a.x < b.x)
		_pairing = true; set_process(true)
		_step()
		return
	await _pair(_items, _total, scan_only)
	if scan_only: get_tree().quit()
	else: queue_free()

## world-space axis aligned faces of a mesh: [{axis, pos, dir (+1/-1, 0 = flat both ways), lo, hi}]; [] when rotated/unsuitable
static func _faces(mi: MeshInstance3D) -> Array:
	var out := []
	var m := mi.mesh
	if m == null: return out
	var gt := mi.global_transform
	for c in 3:
		var col := gt.basis[c]
		var l := col.length()
		if l < 1e-6: return out
		var n := col / l
		if maxf(maxf(absf(n.x), absf(n.y)), absf(n.z)) < 0.9995: return out
	var wa: AABB = gt * m.get_aabb()
	for ax in 3:
		if wa.size[ax] < 0.01:
			out.append({"axis": ax, "pos": wa.position[ax] + wa.size[ax] * 0.5, "dir": 0, "lo": wa.position, "hi": wa.end})
		elif m is BoxMesh and not (ax == 1):
			out.append({"axis": ax, "pos": wa.position[ax], "dir": -1, "lo": wa.position, "hi": wa.end})
			out.append({"axis": ax, "pos": wa.end[ax], "dir": 1, "lo": wa.position, "hi": wa.end})
		elif m is BoxMesh:
			out.append({"axis": ax, "pos": wa.end[ax], "dir": 1, "lo": wa.position, "hi": wa.end})   # undersides are never seen
	return out

static func _look(mi: MeshInstance3D) -> Array:
	var m := mi.get_active_material(0)
	if m is StandardMaterial3D:
		var s := m as StandardMaterial3D
		return [s.albedo_color, s.albedo_texture, s.emission_enabled, s.transparency]
	return [m]

static func _same_look(a: MeshInstance3D, b: MeshInstance3D) -> bool:
	var la := _look(a); var lb := _look(b)
	if la.size() != lb.size(): return false
	if la.size() == 1: return la[0] != null and la[0] == lb[0]
	var ca: Color = la[0]; var cb: Color = lb[0]
	return absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b) + absf(ca.a - cb.a) < 0.04 and la[1] == lb[1] and la[2] == lb[2] and la[3] == lb[3]

static func _skip(p: String) -> bool:
	return p.contains("SignBoard") or p.contains("GardenLife") or p.contains("Hazard_") or p.contains("Label3D")

static func _pair(items: Array, total: int, verbose: bool) -> void:
	items.sort_custom(func(a, b): return a.x < b.x)
	var nudged := {}
	var pairs := 0
	for round_i in 4:   # a nudged piece can land on a third one, so repeat (on the cached faces) until clean
		var rd := {}
		await _round(items, rd, verbose)
		nudged.merge(rd)
		pairs = _last_pairs
		if verbose: print("[clean106] round %d: pairs=%d" % [round_i, pairs])
		if pairs == 0: break
	print("[clean106] meshes=%d candidates=%d nudged=%d left=%d" % [total, items.size(), nudged.size(), pairs])

static var _last_pairs := 0

## warn419: a static coroutine chain (_pair -> _round -> hitch241.wait) still waiting when the game quits (a test that
## ends within the pass, or a quit during it) was left at exit: "6 ObjectDB instances were leaked", "1 resources still in
## use" (this script) and a VariantPools page. The same rounds, the same order and the same 4 ms slices, done here
## from _process, leave nothing behind. `--no-warn419` = the coroutines.
const W419 = preload("res://scripts/level/warn419/warn419.gd")
var _pairing := false
var _pr := 0                 # round (at most 4)
var _pi := 0                 # next piece of this round
var _prd := {}               # this round's nudges
var _pnudged := {}           # every nudge
var _ppairs := 0             # this round's pairs

## spike438: the sort above runs on a worker thread (the comparator only reads each piece's x; nothing else touches
## the list until it is done), and a pairing slice also stops after its own 2.5 ms (hitch241's 4 ms slice is shared and
## its clock starts with the frame's first caller)
const S438 := preload("res://scripts/level/spike438/spike438.gd")
var _sort_task := -1
var _pj := -1                # spike438: the next neighbour of piece _pi (-1: not started)
var _chk_items: Array = []
func _exit_tree() -> void:
	if _sort_task != -1: WorkerThreadPool.wait_for_task_completion(_sort_task); _sort_task = -1   # (pure script: never waits on the main thread)

## perf496: most of the pass was finding out that two pieces are nowhere near each other. After the sort the worker lists
## the pairs that touch or could touch once nudged (SLACK: at most 4 rounds x 6 mm for each of the two), in the old order,
## and only those are looked at here, by the same test at the same moment. A pair left out can't pass it, and the old
## loop's `break` never came before one that does (its 5 cm margin covers the nudges).
const SLACK := 0.05
var _near: Array = []        # [PackedInt32Array of i, j, i, j ...] once the worker is done
var _pc := 0
static func _near496(items: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	var n := items.size()
	var xs := PackedFloat64Array(); xs.resize(n)
	for i in n: xs[i] = items[i].x
	for i in n:
		var fas: Array = items[i].f
		var lo: Vector3 = fas[0].lo; var hi: Vector3 = fas[0].hi      # (every face of a piece carries the piece's box)
		var end: float = hi.x + 0.05 + SLACK
		for j in range(i + 1, n):
			if xs[j] > end: break
			var fbs: Array = items[j].f
			var bl: Vector3 = fbs[0].lo; var bh: Vector3 = fbs[0].hi
			if bl.y > hi.y + SLACK or bh.y < lo.y - SLACK or bl.z > hi.z + SLACK or bh.z < lo.z - SLACK: continue
			var hit := false
			for fa in fas:
				for fb in fbs:
					if fa.axis == fb.axis and absf(fa.pos - fb.pos) <= TOL + SLACK and (fa.dir == 0 or fb.dir == 0 or fa.dir == fb.dir): hit = true; break
				if hit: break
			if hit: out.append(i); out.append(j)
	return out

func _step496() -> void:
	var until := Time.get_ticks_usec() + S438.SLICE_US
	var near: PackedInt32Array = _near[0]
	while true:
		while _pc < near.size():
			if _pc % 16 == 0 and (H241.busy() or Time.get_ticks_usec() >= until): return
			var i := near[_pc]
			if P496.CHECK and (_pc == 0 or near[_pc - 2] != i): _check496(near, i)
			if is_instance_valid(_items[i].mi): _ppairs += _pair_ij(_items, i, near[_pc + 1], _prd, scan_only)
			_pc += 2
		if _next_round(): break
		_pc = 0
	_done()

## `--perf496-check`: none of the pairs left out for piece i passes the old test now
func _check496(near: PackedInt32Array, i: int) -> void:
	var k := {}
	for c in range(_pc, near.size(), 2):
		if near[c] != i: break
		k[near[c + 1]] = true
	var end := -1
	for j in range(i + 1, _items.size()):
		if end < 0 and _items[j].x > _items[i].f[0].hi.x + 0.05: end = j
		if _items[j].x > _items[i].f[0].hi.x + 1.0: break
		if k.has(j) and end < 0: continue
		var hit := false
		for fa in _items[i].f:
			for fb in _items[j].f:
				if fa.axis != fb.axis or absf(fa.pos - fb.pos) > TOL or (fa.dir != 0 and fb.dir != 0 and fa.dir != fb.dir): continue
				var o1: int = (fa.axis + 1) % 3; var o2: int = (fa.axis + 2) % 3
				if minf(fa.hi[o1], fb.hi[o1]) - maxf(fa.lo[o1], fb.lo[o1]) >= MIN_OV and minf(fa.hi[o2], fb.hi[o2]) - maxf(fa.lo[o2], fb.lo[o2]) >= MIN_OV: hit = true
		P496.check("clean106 left out", not hit)

## the end of a round: true when the pass is over
func _next_round() -> bool:
	_last_pairs = _ppairs
	_pnudged.merge(_prd)
	if scan_only: print("[clean106] round %d: pairs=%d" % [_pr, _ppairs])
	if _ppairs == 0 or _pr == 3: return true
	_pr += 1; _pi = 0; _prd = {}; _ppairs = 0
	return false

func _done() -> void:
	_pairing = false; set_process(false)
	print("[clean106] meshes=%d candidates=%d nudged=%d left=%d" % [_total, _items.size(), _pnudged.size(), _ppairs])
	if P496.LOG:     # where every nudged piece ended up, to compare two runs
		var rows: Array = []
		for k in _pnudged:
			var m := instance_from_id(int(String(k).get_slice("_", 0))) as Node3D
			if m: rows.append("%s %s" % [String(k).get_slice("_", 1), m.global_position.snappedf(0.0001)])
		rows.sort(); print("[perf496] clean106 nudged %d hash %d" % [rows.size(), hash(rows)])
	if scan_only: get_tree().quit()
	else: queue_free()

func _step() -> void:
	var until := Time.get_ticks_usec() + S438.SLICE_US
	while true:
		while _pi < _items.size():
			if H241.busy(): return   # this frame's slice is spent: on next frame
			if S438.ON and Time.get_ticks_usec() >= until: return     # spike438
			var A: Dictionary = _items[_pi]
			if S438.ON and is_instance_valid(A.mi):     # spike438: a long piece's pass over its neighbours resumes next frame
				if _pj < 0: _pj = _pi + 1
				while _pj < _items.size():
					if (_items[_pj] as Dictionary).x > A.f[0].hi.x + 0.05: break
					_ppairs += _pair_ij(_items, _pi, _pj, _prd, scan_only)
					_pj += 1
					if _pj % 16 == 0 and Time.get_ticks_usec() >= until: return
				_pj = -1
			elif is_instance_valid(A.mi): _ppairs += _pairs_of(_items, _pi, _prd, scan_only)
			_pi += 1
		if _next_round(): break
	_done()

static func _round(items: Array, nudged: Dictionary, verbose: bool) -> void:
	var pairs := 0
	for i in items.size():
		var A: Dictionary = items[i]
		if H241.busy(): await H241.wait()
		if not is_instance_valid(A.mi): continue
		pairs += _pairs_of(items, i, nudged, verbose)
	_last_pairs = pairs

## the pairs of piece i with the pieces after it, nudging the smaller one of each
static func _pairs_of(items: Array, i: int, nudged: Dictionary, verbose: bool) -> int:
	var pairs := 0
	var A: Dictionary = items[i]
	for j in range(i + 1, items.size()):
		var B: Dictionary = items[j]
		if B.x > A.f[0].hi.x + 0.05: break
		pairs += _pair_ij(items, i, j, nudged, verbose)
	return pairs

## (spike438: the body of _pairs_of for one later piece j, so a long piece's pass can be split over frames)
static func _pair_ij(items: Array, i: int, j: int, nudged: Dictionary, verbose: bool) -> int:
	var pairs := 0
	var A: Dictionary = items[i]
	var B: Dictionary = items[j]
	if not is_instance_valid(B.mi): return 0
	var hit := false
	for fa in A.f:
		for fb in B.f:
			if fa.axis != fb.axis or absf(fa.pos - fb.pos) > TOL: continue
			if fa.dir != 0 and fb.dir != 0 and fa.dir != fb.dir: continue
			var ax: int = fa.axis
			var o1 := (ax + 1) % 3; var o2 := (ax + 2) % 3
			var ov1 := minf(fa.hi[o1], fb.hi[o1]) - maxf(fa.lo[o1], fb.lo[o1])
			var ov2 := minf(fa.hi[o2], fb.hi[o2]) - maxf(fa.lo[o2], fb.lo[o2])
			if ov1 < MIN_OV or ov2 < MIN_OV: continue
			var a: MeshInstance3D = A.mi; var b: MeshInstance3D = B.mi
			if _same_look(a, b): continue
			pairs += 1
			# the smaller footprint (trim, decal) moves out; ties move B
			var areaA: float = (fa.hi[o1] - fa.lo[o1]) * (fa.hi[o2] - fa.lo[o2])
			var areaB: float = (fb.hi[o1] - fb.lo[o1]) * (fb.hi[o2] - fb.lo[o2])
			var mv: MeshInstance3D = a if areaA < areaB else b
			var fm: Dictionary = fa if mv == a else fb
			var fo: Dictionary = fb if mv == a else fa
			var dir: int = fm.dir if fm.dir != 0 else fo.dir
			if dir == 0:
				dir = 1 if ax == 1 else 0
				if dir == 0 and mv.mesh is QuadMesh:
					dir = 1 if (mv.global_transform.basis.z[ax] > 0.0) else -1
			var key := "%d_%d" % [mv.get_instance_id(), ax]
			var did := false
			if dir != 0 and not nudged.has(key):
				nudged[key] = true
				mv.global_position += Vector3(ax == 0, ax == 1, ax == 2) * float(dir) * NUDGE
				_shift(mv, items, ax, float(dir) * NUDGE)
				did = true
			if verbose:
				print("[clean106-pair] axis=%s pos=%.3f at=(%.1f,%.1f,%.1f) %s%s | %s%s" % ["xyz"[ax], fa.pos, a.global_position.x, a.global_position.y, a.global_position.z, a.get_path(), " (moved)" if did and mv == a else "", b.get_path(), " (moved)" if did and mv == b else ""])
			hit = true; break
		if hit: break
	return pairs

## keep the cached faces of a moved piece in step with it
static func _shift(mv: MeshInstance3D, items: Array, ax: int, d: float) -> void:
	for it in items:
		if it.mi != mv: continue
		for f in it.f:
			f.lo[ax] += d; f.hi[ax] += d
			if f.axis == ax: f.pos += d
		if ax == 0: it.x += d
		return
