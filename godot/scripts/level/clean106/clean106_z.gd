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
	if _pairing: _step(); return
	_f += 1
	if _f < WAIT: return
	if _stack.is_empty() and _f == WAIT: _stack.append(get_tree().root)
	# walk the tree a slice per frame (no hitch), then pair up in one go
	var budget := 1500
	while budget > 0 and not _stack.is_empty():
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

func _step() -> void:
	while true:
		while _pi < _items.size():
			if H241.busy(): return   # this frame's slice is spent: on next frame
			var A: Dictionary = _items[_pi]
			if is_instance_valid(A.mi): _ppairs += _pairs_of(_items, _pi, _prd, scan_only)
			_pi += 1
		_last_pairs = _ppairs
		_pnudged.merge(_prd)
		if scan_only: print("[clean106] round %d: pairs=%d" % [_pr, _ppairs])
		if _ppairs == 0 or _pr == 3: break
		_pr += 1; _pi = 0; _prd = {}; _ppairs = 0
	_pairing = false; set_process(false)
	print("[clean106] meshes=%d candidates=%d nudged=%d left=%d" % [_total, _items.size(), _pnudged.size(), _ppairs])
	if scan_only: get_tree().quit()
	else: queue_free()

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
		if not is_instance_valid(B.mi): continue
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
