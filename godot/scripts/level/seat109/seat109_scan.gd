extends Node
## seat109: props that float above the floor or sink into it look sloppy. About 3 s after the level is built this
## walks the visible props (small meshes and MultiMesh instances), casts rays straight down through a few points of
## each footprint against the FLOOR colliders (big static boxes / trimeshes, not other props) and finds
##   FLOAT  base more than 4 cm above the floor (gap up to 60 cm, and nothing visible holding it up), or
##   SINK   most of the footprint more than 8 cm into a hard floor (props meant to be embedded are skipped).
## The settle pass then slides those visual meshes straight down / up onto the floor. Collision bodies are never
## moved (any body parented to a moved mesh is put back where it was). Work is spread over frames, then it frees itself.
##   --no-seat109      leave it out
##   --seat109-scan    headless audit: prints before / after, grouped by builder script and by area, then quits
const WAIT := 120
const FLOAT_MIN := 0.04
const FLOAT_MAX := 0.6
const SINK_MIN := 0.08
const NAME_SKIP := ["post", "pile", "rail", "decal", "water", "grass", "hazard", "label", "sign", "stripe", "lip", "glow", "bolt", "weld", "shadow", "puddle", "moss", "leaf", "flower", "vine", "rope", "cable", "chain", "wire", "fx", "particle", "spark", "beam", "roots", "stump", "rubble", "scrap", "junk", "heap", "dune", "rock", "boulder", "bush", "dirt", "mud", "ripple", "foam", "cloud", "sky", "star", "life", "pool", "debris", "ivy", "tuft", "hose", "anim", "swing", "event", "sidejobs", "s30", "crew", "dock_bot", "forklift", "washer", "dodger", "enemy", "player", "gondola", "pendant", "bunting", "awning"]
var _kw := {}
var _lowest := {}
var scan_only := false
var L: Node
var _f := 0
var _phase := 0
var _stack: Array = []
var _cand: Array = []     # {mi, mm (-1 for a plain mesh), wa: AABB}
var _all: Array = []      # supporting boxes (AABBs of every visible mesh)
var _i := 0
var _found: Array = []
var _skipped := 0
var _total := 0
var _space: PhysicsDirectSpaceState3D
var _floor_cache := {}
var _before := {}
var _fixed := 0

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-seat109")

static func install(Lv: Node) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seat109-shots="):
			var sh := Node.new(); sh.set_script(load("res://scripts/level/seat109/seat109_shots.gd")); Lv.add_child(sh)
	var scan := OS.get_cmdline_user_args().has("--seat109-scan")
	if not on() and not scan: return
	var n := new(); n.name = "Seat109"; n.scan_only = scan; n.L = Lv
	Lv.add_child(n)

## called by the level while building, only for --seat109-scan: remember which script built a mesh
static func tag(mi: Node) -> void:
	for fr in get_stack():
		var s: String = fr.get("source", "")
		if s.contains("level_skyharbor.gd") or s.contains("seat109"): continue
		mi.set_meta("src", s.get_file() + ":" + str(fr.get("line", 0)))
		return

const H241 := preload("res://scripts/level/hitch241/hitch241.gd")

func _process(_dt: float) -> void:
	_f += 1
	if _f < WAIT: return
	var budget := 1500 if not scan_only else 100000
	match _phase:
		0:
			_stack.append(get_tree().root); _phase = 1
		1:
			while budget > 0 and (not _stack.is_empty() or not _mmp.is_empty()):
				budget -= 1
				if H241.busy() and not scan_only: break   # hitch241: also stop when the frame's time slice is spent
				if not _mmp.is_empty(): _mm_more(); continue     # spike435: a MultiMesh's instances, a few at a time
				var nx: Variant = _stack.pop_back()
				if is_instance_valid(nx): _visit(nx)   # nodes can be freed mid-scan by late clean-up passes
			if _stack.is_empty() and _mmp.is_empty() and S435.ON and H241.ON and not scan_only:
				_phase = 3; _ss = 0; _si = 0     # spike435: the two sorts over the next frames
			elif _stack.is_empty() and _mmp.is_empty():
				if H241.ON: _cand = H241.sort_cands_x(_cand)
				else: _cand.sort_custom(func(a, b): return a.wa.position.x < b.wa.position.x)
				if H241.ON: _all = H241.sort_boxes_x(_all)
				else: _all.sort_custom(func(a, b): return a.position.x < b.position.x)
				_space = get_tree().root.world_3d.direct_space_state
				_phase = 2; _i = 0
		3:
			if _sort_more():
				_space = get_tree().root.world_3d.direct_space_state
				_phase = 2; _i = 0
		2:
			var per := 25 if not scan_only else 100000
			while per > 0 and _i < _cand.size():
				per -= 1
				if H241.busy() and not scan_only: break
				var r := _test(_cand[_i]); _i += 1
				if not r.is_empty(): _found.append(r)
			if _i >= _cand.size():
				if S532.CHECK: print("[spike532-check] seat109: %d asked, %d boxes, %d wide, %d props to settle" % [_asked, _all.size(), _wide.size(), _found.size()])
				_report("before")
				set_process(false)
				if on(): _settle()
				if scan_only: _rescan()
				else: queue_free()

func _skipname(p: String) -> bool:
	var l := p.to_lower()
	for k in NAME_SKIP:
		if l.contains(k):
			_kw[k] = _kw.get(k, 0) + 1
			return true
	return false

func _visit(n: Node) -> void:
	if n is StaticBody3D and n.is_in_group("crate") and n.get("size") is float:
		# breakable crates: judge the crate as a whole (box on its spot), never its badges / model pieces
		var cs: float = n.get("size")
		var cb := AABB((n as Node3D).global_position + Vector3(-cs * 0.5, 0, -cs * 0.5), Vector3(cs, cs, cs))
		_total += 1
		_cand.append({"n": n, "k": -1, "wa": cb, "fixed": true})
		return
	for c in n.get_children(): _stack.append(c)
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.mesh == null or not mi.is_visible_in_tree(): return
		if mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: return
		_total += 1
		var wa: AABB = mi.global_transform * mi.mesh.get_aabb()
		_box(wa)
		_consider(mi, -1, wa, mi.mesh)
	elif n is MultiMeshInstance3D:
		var mmi := n as MultiMeshInstance3D
		var mm := mmi.multimesh
		if mm == null or mm.mesh == null or not mmi.is_visible_in_tree(): return
		if mm.mesh is BoxMesh: return   # lattice towers / girders: beams are meant to run into the ground
		var ab := mm.mesh.get_aabb()
		if S435.ON and not scan_only:
			_mmp = [mmi.get_instance_id(), 0, mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count]
			return
		for k in mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count:
			var wa: AABB = (mmi.global_transform * mm.get_instance_transform(k)) * ab
			_total += 1
			_box(wa)
			_consider(mmi, k, wa, mm.mesh)

## spike435: a MultiMesh's instances judged a few at a time (they were all judged in the frame the node was met: up to
## 36 ms), in the same order and before the next node, so _all and _cand come out the same
const S435 := preload("res://scripts/level/spike435/spike435.gd")
var _mmp: Array = []         # [MultiMeshInstance3D instance id, next instance, count]
func _mm_more() -> void:
	var o = instance_from_id(int(_mmp[0]))
	if o == null or not is_instance_valid(o): _mmp = []; return
	var mmi := o as MultiMeshInstance3D
	var mm := mmi.multimesh
	if mm == null or mm.mesh == null: _mmp = []; return
	var ab := mm.mesh.get_aabb()
	var k: int = _mmp[1]
	var e := mini(int(_mmp[2]), k + 16)
	while k < e:
		var wa: AABB = (mmi.global_transform * mm.get_instance_transform(k)) * ab
		_total += 1
		_box(wa)
		_consider(mmi, k, wa, mm.mesh)
		k += 1
	if k >= int(_mmp[2]): _mmp = []
	else: _mmp[1] = k

## spike435: hitch241's two sorts (the same Vector2(x, index) keys and the engine's sort) over several frames: the
## keys, the sort and the rebuild of each list are steps of their own, a rebuild going on while the slice lasts
var _ss := 0
var _sk: Array = []
var _sout: Array = []
var _si := 0
func _sort_more() -> bool:
	var until := Time.get_ticks_usec() + S435.SLICE_US
	var src: Array = _cand if _ss < 3 else _all
	match _ss % 3:
		0:
			if _si == 0 and _sk.size() != src.size(): _sk = []; _sk.resize(src.size())
			while _si < src.size():
				_sk[_si] = Vector2(((src[_si].wa if _ss < 3 else src[_si]) as AABB).position.x, _si)
				_si += 1
				if _si % 256 == 0 and Time.get_ticks_usec() >= until: return false
			_ss += 1
		1:
			if S532.ON and _sk.size() > 2000:     # spike532: on a worker thread (14 ms for the 45,000 boxes)
				if _task < 0: _task = WorkerThreadPool.add_task(_sort_keys.bind(_sk)); return false
				if not WorkerThreadPool.is_task_completed(_task): return false
				_join()
			else: _sk.sort()
			_sout = []; _sout.resize(src.size()); _si = 0
			_ss += 1
		2:
			while _si < _sk.size():
				_sout[_si] = src[int((_sk[_si] as Vector2).y)]
				_si += 1
				if _si % 256 == 0 and Time.get_ticks_usec() >= until: return false
			if S435.CHECK:
				var ref: Array = H241.sort_cands_x(src) if _ss < 3 else H241.sort_boxes_x(src)
				S435.check("seat109 sort", ref == _sout, "%d" % _sout.size())
			if _ss < 3: _cand = _sout
			else: _all = _sout
			_sk = []; _sout = []; _si = 0
			_ss += 1
	return _ss >= 6

var _task := -1
static func _sort_keys(a: Array) -> void: a.sort()
func _join() -> void:
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task); _task = -1
func _exit_tree() -> void: _join()

func _consider(n: Node3D, k: int, wa: AABB, m: Mesh) -> void:
	if m is PlaneMesh or m is QuadMesh or m is RibbonTrailMesh or m is PointMesh: return
	var s := wa.size
	if absf(n.global_transform.basis.y.normalized().y) < 0.99: return   # leaning / lying meshes are pipes, ramps, rotors
	if n is MeshInstance3D:
		var em := (n as MeshInstance3D).get_active_material(0)
		if em is StandardMaterial3D and (em as StandardMaterial3D).emission_enabled: return   # glowing pickups and lamps hover on purpose
	if s.y >= 2.5 * maxf(s.x, s.z): return   # posts and poles are meant to be planted
	if s.y < 0.1 or s.y > 3.5 or s.x < 0.15 or s.z < 0.15 or s.x > 4.0 or s.z > 4.0: return
	if _skipname(str(n.get_path())): _skipped += 1; return
	if k < 0 and _part_of_bigger(n as MeshInstance3D, wa): return
	_cand.append({"n": n, "k": k, "wa": wa})

## a piece of a composite prop (wheelbarrow tub, hedge ball on its pot) is held up by its sibling parts: only the
## lowest piece of such a holder is judged against the floor
func _part_of_bigger(mi: MeshInstance3D, wa: AABB) -> bool:
	var p := mi.get_parent()
	if p == null or p == L or str(p.name).begins_with("Spread_"): return false
	var id := p.get_instance_id()
	if not _lowest.has(id):
		var lo := INF; var cnt := 0
		for c in p.get_children():
			if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
				cnt += 1
				lo = minf(lo, ((c as MeshInstance3D).global_transform * (c as MeshInstance3D).mesh.get_aabb()).position.y)
		_lowest[id] = lo if cnt >= 3 else -INF
	return wa.position.y > float(_lowest[id]) + 0.03

func _is_floor(co: Object) -> bool:
	var id := co.get_instance_id()
	if _floor_cache.has(id): return _floor_cache[id]
	var ok := false
	if co is StaticBody3D:
		for c in (co as Node).get_children():
			if c is CollisionShape3D and (c as CollisionShape3D).shape != null:
				var sh: Shape3D = (c as CollisionShape3D).shape
				var gs := (c as Node3D).global_transform.basis.get_scale()
				if sh is BoxShape3D:
					var b := (sh as BoxShape3D).size * gs
					ok = b.x * b.z >= 4.0 and maxf(b.x, b.z) >= 2.5
				elif sh is CylinderShape3D:
					ok = (sh as CylinderShape3D).radius * maxf(gs.x, gs.z) >= 1.5
				elif sh is ConcavePolygonShape3D or sh is HeightMapShape3D:
					ok = true
			if ok: break
	_floor_cache[id] = ok
	return ok

## floor height under (x, z), looking down from y0; INF when there is none
func _floor_y(x: float, z: float, y0: float, y1: float) -> float:
	var ex: Array[RID] = []
	for _t in 5:
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, y0, z), Vector3(x, y1, z), 1)
		q.exclude = ex
		var h := _space.intersect_ray(q)
		if h.is_empty(): return INF
		var co: Object = h.collider
		if _is_floor(co) and h.normal.y > 0.7: return h.position.y
		ex.append(h.rid)
	return INF

const S532 := preload("res://scripts/level/spike532/spike532.gd")
var _wide: Array = []        # spike532: the boxes of _all too wide to be found by where they start
func _box(wa: AABB) -> void:
	_all.append(wa)
	if wa.size.x > S532.WIDE: _wide.append(wa)

func _supported(wa: AABB) -> bool:
	if not S532.ON: return _held_by(_all, 0, true, wa)
	var r := _held_by(_all, S532.from(_all, wa.position.x - S532.WIDE - 0.01), true, wa) or _held_by(_wide, 0, false, wa)
	if S532.CHECK:
		_asked += 1
		if r != _held_by(_all, 0, true, wa): print("[spike532-check] seat109 DIFFERENT at ", wa)
	return r
var _asked := 0

## (`by_x`: the boxes are sorted by where they start)
func _held_by(boxes: Array, start: int, by_x: bool, wa: AABB) -> bool:
	# anything visible whose top is at this prop's base (and under most of its footprint) holds it up
	var base := wa.position.y
	for i in range(start, boxes.size()):
		var b: AABB = boxes[i]
		if by_x and b.position.x > wa.end.x: break
		if b.end.x < wa.position.x: continue
		# a visible mesh whose body holds the base (rests on it, or the prop is set into it)
		if b.position.y > base + 0.02 or b.end.y < base - 0.05 or b.size.y < 0.02: continue
		var ox := minf(b.end.x, wa.end.x) - maxf(b.position.x, wa.position.x)
		var oz := minf(b.end.z, wa.end.z) - maxf(b.position.z, wa.position.z)
		if ox > 0.1 and oz > 0.1 and ox * oz > 0.3 * wa.size.x * wa.size.z and b.size.x * b.size.z < 40.0 and not (b.position.is_equal_approx(wa.position) and b.size.is_equal_approx(wa.size)):
			return true
	return false

func _test(c: Dictionary) -> Dictionary:
	if not is_instance_valid(c.n): return {}   # merged away or cleaned up since the walk
	var wa: AABB = c.wa
	var cx := wa.position.x + wa.size.x * 0.5; var cz := wa.position.z + wa.size.z * 0.5
	var hx := wa.size.x * 0.35; var hz := wa.size.z * 0.35
	var pts := [Vector2(cx, cz), Vector2(cx - hx, cz - hz), Vector2(cx + hx, cz - hz), Vector2(cx - hx, cz + hz), Vector2(cx + hx, cz + hz)]
	var base := wa.position.y; var top := wa.end.y
	var fl := []; var sk := []
	var lows := []
	for p in pts:
		var y := _floor_y(p.x, p.y, top + 0.05, base - FLOAT_MAX - 0.1)
		lows.append(y)
		if y == INF: continue
		if base - y >= FLOAT_MIN and base - y <= FLOAT_MAX: fl.append(base - y)
		elif y - base >= SINK_MIN: sk.append(y - base)
	# gaps measured only to the nearest floor in the footprint: a prop that is held at one side is not floating
	var kind := ""
	var amt := 0.0
	if fl.size() >= 4 and sk.is_empty():
		var mn := 99.0; var mx := 0.0
		for g in fl: mn = minf(mn, g); mx = maxf(mx, g)
		if mx - mn < 0.03 and not _supported(wa): kind = "FLOAT"; amt = mn
	elif sk.size() >= 3:
		var mn := 99.0
		for g in sk: mn = minf(mn, g)
		# props buried more than half (or floors that are just a neighbouring step) are not a footprint problem
		if mn <= minf(0.4, wa.size.y * 0.5): kind = "SINK"; amt = mn
	if kind == "": return {}
	var n: Node3D = c.n
	return {"kind": kind, "amt": amt, "fixed": c.get("fixed", false), "n": n, "k": c.k, "wa": wa, "src": _src(n), "area": _area(cx, cz, base)}

func _desc(n: Node) -> String:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		var m := mi.get_active_material(0)
		var col := ""
		if m is StandardMaterial3D: col = (m as StandardMaterial3D).albedo_color.to_html(false)
		return "mesh=%s col=%s sibs=%d par=%s" % [mi.mesh.get_class(), col, mi.get_parent().get_child_count(), mi.get_parent().get_class()]
	return n.get_class()

func _src(n: Node) -> String:
	if n.has_meta("src"): return str(n.get_meta("src")).split(":")[0]
	# group by the nearest named ancestor chain instead
	var p := n.get_parent(); var out := []
	while p != null and p != L and out.size() < 2:
		if not str(p.name).begins_with("@"): out.append(str(p.name))
		p = p.get_parent()
	return "/".join(out) if not out.is_empty() else "(level root)"

func _area(x: float, z: float, y: float) -> String:
	var best := "?"; var bd := 1e9
	if L != null and "islands" in L:
		for k in L.islands:
			var r: Rect2 = L.islands[k]
			var d := 0.0
			var q := Vector2(x, z)
			if r.has_point(q): d = absf(float(L.heights.get(k, 0.0)) - y) * 0.1
			else: d = r.get_center().distance_to(q) + 5.0
			if d < bd: bd = d; best = str(k)
	return best

func _report(tag_: String) -> void:
	if not scan_only: return
	var by_src := {}; var by_area := {}
	var nf := 0; var ns := 0
	for r in _found:
		if r.kind == "FLOAT": nf += 1
		else: ns += 1
		by_src[r.src] = by_src.get(r.src, 0) + 1
		by_area[r.area] = by_area.get(r.area, 0) + 1
		if tag_ == "before":
			var w: AABB = r.wa
			print("[seat109-item] %s %.3f src=%s area=%s at=(%.2f,%.2f,%.2f) size=(%.2f,%.2f,%.2f) %s%s %s" % [r.kind, r.amt, r.src, r.area, w.position.x + w.size.x * 0.5, w.position.y, w.position.z + w.size.z * 0.5, w.size.x, w.size.y, w.size.z, r.n.get_path(), (" #%d" % r.k) if r.k >= 0 else "", _desc(r.n)])
	if tag_ == "before": print("[seat109-kw] ", _kw)
	print("[seat109] %s: meshes=%d candidates=%d skipped_by_name=%d float=%d sink=%d" % [tag_, _total, _cand.size(), _skipped, nf, ns])
	for k in by_src: print("[seat109-src] %s %s=%d" % [tag_, k, by_src[k]])
	for k in by_area: print("[seat109-area] %s %s=%d" % [tag_, k, by_area[k]])

## slide the visual mesh straight onto the floor; collision stays exactly where it was
func _settle() -> void:
	for r in _found:
		var n0 = r.n
		if not is_instance_valid(n0) or r.fixed: continue
		var n: Node3D = n0
		# only stand-alone pieces (placed straight under the level or a Spread_ group) are slid; parts of a prop
		# built as a holder with children are left to their builder
		if r.k < 0 and r.kind == "FLOAT" and not (n.get_parent() == L or str(n.get_parent().name).begins_with("Spread_")): continue
		var dy: float = -r.amt if r.kind == "FLOAT" else r.amt
		if r.k >= 0:
			var mmi := n as MultiMeshInstance3D
			var t := mmi.multimesh.get_instance_transform(r.k)
			t.origin.y += dy / maxf(mmi.global_transform.basis.y.length(), 0.001)
			mmi.multimesh.set_instance_transform(r.k, t)
			_fixed += 1
			continue
		var bodies := []
		for b in _bodies_under(n): bodies.append([b, b.global_transform])
		n.global_position.y += dy
		for e in bodies: e[0].global_transform = e[1]
		_fixed += 1
	if scan_only: print("[seat109] settled %d props" % _fixed)

func _bodies_under(n: Node) -> Array:
	var out := []
	for c in n.get_children():
		if c is CollisionObject3D: out.append(c)
		elif c is Node3D: out.append_array(_bodies_under(c))
	return out

func _rescan() -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self, true): return
	_found.clear(); _cand.clear(); _all.clear(); _wide.clear(); _floor_cache.clear(); _skipped = 0; _total = 0
	_stack.append(get_tree().root)
	while not _stack.is_empty(): _visit(_stack.pop_back())
	_cand.sort_custom(func(a, b): return a.wa.position.x < b.wa.position.x)
	_all.sort_custom(func(a, b): return a.position.x < b.position.x)
	for c in _cand:
		var r := _test(c)
		if not r.is_empty(): _found.append(r)
	_report("after")
	get_tree().quit()
