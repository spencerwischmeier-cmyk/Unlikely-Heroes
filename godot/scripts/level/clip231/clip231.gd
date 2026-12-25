extends Node
## clip231: citizens, Dodger and bots clipping through props (fixes; `--no-clip231` turns them off).
## Found with clip231_probe.gd (`--clip231-probe`, visible meshes checked as triangles, colliders and agents):
##  - A breakable sprocket crate stood where someone stands still: Mabbet, the plaza stallkeeper who gives the
##    Snoop Cams job, was inside a big crate the whole time (crate spot (-8, 0, 44), Mabbet at (-7, 0, 43.4)). Once the
##    level is up, any crate that overlaps a citizen who stays put moves to the nearest free spot (no collider in
##    its box, floor under it, clear of the people), 1.6-3.2 m away from them.
##  - The panic crowd's walk grid (crowd.gd) marks a 1 m cell blocked only when a ray down its centre hits
##    something above the floor on collision layer 1, so props with no collider (clutter scatter, kit-bashed
##    dressing, batched pieces) and thin ones that miss the centre (railings, bench legs, counters) were walked
##    through. Once the crowd has scanned and the static batcher is done, every still visible mesh in a crowd
##    layer is sampled along its triangles (0.4 m steps); a cell gets blocked where some of the mesh stands
##    between 0.25 and 1.7 m above that cell's floor, and the layer's path grid is rebuilt. Crowd only: the
##    player, bots and collisions are untouched. (`--no-clip231-grid` leaves the grid as it was.)
## `--clip231-log` prints what moved and how many cells were blocked per layer.

const L1083 := preload("res://scripts/level/l1083/l1083.gd")
const T1128 := preload("res://scripts/level/t1128/t1128.gd")
const L1130 := preload("res://scripts/level/l1130/l1130.gd")
const O638 := preload("res://scripts/level/o638/o638.gd")
const P289 := preload("res://scripts/level/perf289/perf289.gd")
const P499 := preload("res://scripts/level/perf499/perf499.gd")
const M319 := preload("res://scripts/level/mem319/mem319.gd")
var _a := OS.get_cmdline_user_args()
var t := 0.0
var stage := 0
var first := {}      # citizen id -> position at the first look
var log_on := _a.has("--clip231-log")

func _ready() -> void:
	pass

func _citizens() -> Array:
	var out: Array = []
	var st: Array = [Game.main]
	while not st.is_empty():
		var n: Node = st.pop_back()
		if n is Node3D and String(n.scene_file_path).get_file().begins_with("cit_"):
			if (n as Node3D).is_visible_in_tree(): out.append(n)
			continue
		for c in n.get_children(): st.append(c)
	return out

## spike427: _citizens()'s walk over Main (~30,000 nodes, 30 ms, done twice) a slice a frame, in the same order; the
## second look reuses the list (a citizen not in it was not in `first` either), keeping the ones still in the tree and
## shown, as the second walk did
const S427 := preload("res://scripts/level/spike427/spike427.gd")
var _cw: Array = []          # stack of instance ids
var _cw_out: Array = []      # citizens' instance ids, in _citizens() order
var _cw_react: Array = []    # React* props met on the way (for _react_props)
var _cw_state := 0           # 0 not started, 1 walking, 2 done
func _cit_walk() -> bool:
	if _cw_state == 2: return true
	if _cw_state == 0:
		_cw_state = 1; _cw = [Game.main.get_instance_id()]
		if S435.ON: get_tree().node_added.connect(_cw_added)      # spike435: the tree as it was when the walk began
		if S427.CHECK: _cw_snap = _citizens().map(func(c): return c.get_instance_id())
	var until := Time.get_ticks_usec() + S427.SLICE_US
	var k := 0
	while not _cw.is_empty():
		var nd = instance_from_id(int(_cw.pop_back()))
		if nd == null or not is_instance_valid(nd): continue
		var n: Node = nd
		if n is Node3D and String(n.scene_file_path).get_file().begins_with("cit_"):
			if not _cw_new.has(n.get_instance_id()): _cw_out.append(n.get_instance_id())
		else:
			if n is Node3D and String(n.name).begins_with("React"): _cw_react.append(n.get_instance_id())
			for c in n.get_children(): _cw.append(c.get_instance_id())
		k += 1
		if k % 32 == 0 and Time.get_ticks_usec() >= until: return false
	_cw_state = 2
	if get_tree().node_added.is_connected(_cw_added): get_tree().node_added.disconnect(_cw_added)
	_cw_new = {}
	return true

## spike435: a citizen made while the walk went on was not in the one search _citizens() made (the walk spans frames)
const S435 := preload("res://scripts/level/spike435/spike435.gd")
const S438 := preload("res://scripts/level/spike438/spike438.gd")
const P495 := preload("res://scripts/level/phone495/phone495.gd")      # phone495: phones: not in fights, sliced rebuild
const O866 := preload("res://scripts/level/o866/o866.gd")            # o866: the grid's heavy part on a worker thread
var _o866 := false
const PM344 := preload("res://scripts/level/phonemem344/phonemem344.gd")
var _cw_new := {}            # instance ids of nodes added since the walk began
var _cw_snap: Array = []     # (--spike427-check: _citizens() when the walk began)
func _cw_added(n: Node) -> void:
	_cw_new[n.get_instance_id()] = true

func _shown(id) -> bool:
	var q = instance_from_id(int(id))
	return q != null and is_instance_valid(q) and (q as Node).is_inside_tree() and (q as Node3D).is_visible_in_tree()

func _cit_list() -> Array:
	var out: Array = []
	for id in _cw_out:
		var n = instance_from_id(int(id))
		if n != null and is_instance_valid(n) and (n as Node).is_inside_tree() and (n as Node3D).is_visible_in_tree(): out.append(n)
	if S427.CHECK:     # (stage 0: against _citizens() when the walk began; stage 1: the ones in `first`, all that count there)
		var ids := out.map(func(c): return c.get_instance_id())
		var ref: Array = _cw_snap.filter(_shown) if stage == 0 else _citizens().map(func(c): return c.get_instance_id())
		if stage != 0: ids = ids.filter(func(id): return first.has(id)); ref = ref.filter(func(id): return first.has(id))
		S427.check("clip231 citizens", ids == ref, "%d vs %d (stage %d)" % [ids.size(), ref.size(), stage])
	return out

func _process(dt: float) -> void:
	t += dt
	if stage == 0 and t > 8.0:
		if S427.ON and not _cit_walk(): return      # spike427: the citizens are listed a slice a frame
		for c in (_cit_list() if S427.ON else _citizens()): first[c.get_instance_id()] = (c as Node3D).global_position
		stage = 1; t = 0.0
	elif stage == 1 and t > 3.0:
		var still: Array = []
		for c in (_cit_list() if S427.ON else _citizens()):
			var id: int = c.get_instance_id()
			if first.has(id) and (first[id] as Vector3).distance_to((c as Node3D).global_position) < 0.1: still.append((c as Node3D).global_position)
		_crates(still)
		_react_props(still)
		stage = 2
		if _a.has("--no-clip231-grid"): set_process(false)
	elif stage >= 2 and stage != 4 and preload("res://scripts/level/spike294/spike294.gd").hold_build() and (not preload("res://scripts/level/crowd488/crowd488.gd").ON or P495.HOLD): return   # spike294: not during a fight (crowd488: the one-off grid goes on in slices, or the plaza fight is over before it is in)
	elif stage == 2:
		if not _grid_ready(): return
		if P289.ON and not _a.has("--clip231-now"): _scan_begin(); stage = 5      # perf289: the scan in slices too
		else: _grid_start(); stage = 3
	elif stage == 5:
		if _scan_step(Time.get_ticks_usec() + 1500): stage = 3
	elif stage == 3:
		if _grid_step():
			stage = 4
			if not Array(_a).any(func(x): return String(x).begins_with("--clip231-watch=")): set_process(false)
	elif stage == 4:
		_watch(dt)

func _crate_half(c: Node3D) -> Vector3:
	for ch in c.get_children():
		if ch is CollisionShape3D and (ch as CollisionShape3D).shape is BoxShape3D:
			return ((ch as CollisionShape3D).shape as BoxShape3D).size * 0.5 * c.global_transform.basis.get_scale()
	return Vector3(0.8, 0.8, 0.8)

func _crates(still: Array) -> void:
	var space := get_viewport().world_3d.direct_space_state
	for c in get_tree().get_nodes_in_group("crate"):
		if not is_instance_valid(c) or not (c is StaticBody3D): continue
		var cp: Vector3 = (c as Node3D).global_position
		var half := _crate_half(c)
		var who := Vector3.INF
		for p in still:
			if absf(p.y - cp.y) < 1.2 and Vector2(p.x - cp.x, p.z - cp.z).length() < maxf(half.x, half.z) + 0.45: who = p; break
		if who == Vector3.INF: continue
		var away := Vector2(cp.x - who.x, cp.z - who.z)
		if away.length() < 0.01: away = Vector2(1, 0)
		away = away.normalized()
		var spot := Vector3.INF
		for d in [1.2, 1.6, 2.0, 2.4, 2.8, 3.2, 3.8, 4.4]:
			for ang in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.2, -2.2, 2.8, -2.8]:
				var dir := away.rotated(ang)
				var q := Vector3(who.x + dir.x * (d + maxf(half.x, half.z)), cp.y, who.z + dir.y * (d + maxf(half.x, half.z)))
				if _free(space, q, half, c, still): spot = q; break
			if spot != Vector3.INF: break
		if spot == Vector3.INF:
			if log_on: print("[clip231] crate at %s overlaps a citizen, no free spot found" % cp)
			continue
		(c as Node3D).global_position = spot
		if log_on: print("[clip231] crate %s -> %s (a citizen stands at %s)" % [cp.snapped(Vector3.ONE * 0.1), spot.snapped(Vector3.ONE * 0.1), who.snapped(Vector3.ONE * 0.1)])

## the reactive props (react44 / react71: pots, drums, tufts, vending bins) are placed by their own clearance
## check, which doesn't know where the life passes' stallkeepers and loiterers stand: one sits at a docks
## citizen's feet all game. Same rule as the crates: one that a still citizen stands in is moved out to 1 m,
## home and all (it is decoration: no collision, it goes back home after a knock).
func _react_list() -> Array:
	if not S427.ON: return get_tree().root.find_children("React*", "Node3D", true, false)
	var out: Array = []     # spike427: the ones the citizens' walk met (react44 props sit in the level, never in a citizen)
	for id in _cw_react:
		var n = instance_from_id(int(id))
		if n != null and is_instance_valid(n) and (n as Node).is_inside_tree() and String(n.name).begins_with("React"): out.append(n)
	out.reverse()           # the walk goes last child first; React props don't nest, so this is find_children's order
	if S427.CHECK:
		var old := get_tree().root.find_children("React*", "Node3D", true, false).filter(func(r): return r.get_script() and String(r.get_script().resource_path).ends_with("react/react44.gd"))
		var now := out.filter(func(r): return r.get_script() and String(r.get_script().resource_path).ends_with("react/react44.gd"))
		S427.check("clip231 react props", old == now, "%d / %d" % [now.size(), old.size()])
	return out

func _react_props(still: Array) -> void:
	var space := get_viewport().world_3d.direct_space_state
	for r in _react_list():
		if not (r.get_script() and String(r.get_script().resource_path).ends_with("react/react44.gd")): continue
		for it in r.items:
			if not it.has("home") or not (it.get("node") is Node3D) or it.kind == "vend": continue
			var h: Vector3 = it.home
			for p in still:
				var d := Vector2(h.x - p.x, h.z - p.z)
				if absf(p.y - h.y) > 1.2 or d.length() > 0.6: continue
				var away := d.normalized() if d.length() > 0.01 else Vector2(1, 0)
				var to := Vector3.INF
				for ang in [0.0, 0.6, -0.6, 1.2, -1.2, 1.8, -1.8, 2.6, -2.6, PI]:
					var dir := away.rotated(ang)
					var q := Vector3(p.x + dir.x, h.y, p.z + dir.y)
					var rq := PhysicsRayQueryParameters3D.create(q + Vector3(0, 0.5, 0), q + Vector3(0, -0.4, 0))
					var hit := space.intersect_ray(rq)
					if hit.is_empty() or absf((hit.position as Vector3).y - h.y) > 0.15: continue
					var busy := false
					for p2 in still:
						if Vector2(q.x - p2.x, q.z - p2.z).length() < 0.7: busy = true; break
					if busy: continue
					to = q; break
				if to == Vector3.INF: break
				(it.node as Node3D).global_position += to - h
				it.home = to
				if log_on: print("[clip231] %s prop %s -> %s (a citizen stands at %s)" % [r.name, h.snapped(Vector3.ONE * 0.1), to.snapped(Vector3.ONE * 0.1), p.snapped(Vector3.ONE * 0.1)])
				break

func _free(space: PhysicsDirectSpaceState3D, q: Vector3, half: Vector3, self_body: Node, still: Array) -> bool:
	for p in still:
		if absf(p.y - q.y) < 1.2 and Vector2(p.x - q.x, p.z - q.z).length() < maxf(half.x, half.z) + 0.6: return false
	# floor right under it
	var rq := PhysicsRayQueryParameters3D.create(q + Vector3(0, 0.5, 0), q + Vector3(0, -0.4, 0))
	rq.exclude = [(self_body as CollisionObject3D).get_rid()]
	var hit := space.intersect_ray(rq)
	if hit.is_empty() or absf((hit.position as Vector3).y - q.y) > 0.15: return false
	# nothing in its box (lifted clear of the floor)
	var bs := BoxShape3D.new(); bs.size = half * 2.0 + Vector3(0.1, -0.1, 0.1)
	var sq := PhysicsShapeQueryParameters3D.new(); sq.shape = bs
	sq.transform = Transform3D(Basis(), q + Vector3(0, half.y + 0.08, 0))
	sq.exclude = [(self_body as CollisionObject3D).get_rid()]
	sq.collide_with_areas = false
	return space.intersect_shape(sq, 1).is_empty()

# ---------------------------------------------------------------- the crowd's walk grid vs visible meshes
const BAND_LO := 0.25
const BAND_HI := 1.7
const SKIP_SHADERS := ["lawn", "grass", "leaf", "ground", "garden_surface", "deck_fill", "water", "cloud", "sky"]
const SKIP_NAMES := ["grass", "lawn", "leaf", "decal", "puddle", "shadow", "glass", "beam", "fog", "dust", "mote", "rug"]
var crowd: Node
var _work: Array = []       # [mesh faces, Array[Transform3D]]
var _wi := 0
var _faces := {}            # Mesh -> faces
var _blocked := {}          # layer index -> count
var _t0 := 0
var _cpu_us := 0
var _space: RID
var _bodies: Array[RID] = []
var _shapes := {}           # Mesh -> ConcavePolygonShape3D
var _q: PhysicsShapeQueryParameters3D
var _li := 0
var _wait_frames := 0
var _cur := RID()

## soak258: a quit-to-title (scene reload) or quit while the grid work is still running left the private physics
## space and its bodies behind (Jolt RIDs, one set per reload): free them with the node.
func _exit_tree() -> void:
	O866.end(self)
	if _cur.is_valid() and not _bodies.has(_cur): PhysicsServer3D.free_rid(_cur)
	_cur = RID()
	for b in _bodies: PhysicsServer3D.free_rid(b)
	_bodies.clear()
	if _space.is_valid(): PhysicsServer3D.free_rid(_space)
	_space = RID()
var _cur_n := 0
var _ci := 0
var _hit_cells: Array[Vector2i] = []

func _grid_ready() -> bool:
	if crowd == null and S438.ON:    # spike438: the search for the crowd a slice a frame (one search took 18 ms)
		if _cw438 == null: _cw438 = S435.Walk.new(get_tree().root); _crowd_id = 0
		if not _cw438.step(Time.get_ticks_usec() + S438.SLICE_US, _crowd_visit): return false
		_cw438 = null
		var q = instance_from_id(_crowd_id) if _crowd_id != 0 else null
		crowd = q if q != null and is_instance_valid(q) and (q as Node).is_inside_tree() else null
		if S438.CHECK: S438.check("clip231 crowd", crowd == _crowd_old(), str(crowd))
		if crowd == null: return t > 60.0 and _give_up()
	if crowd == null:
		crowd = _crowd_old()
		if crowd == null: return t > 60.0 and _give_up()
	for ly in crowd.layers:
		if ly.astar == null: return false
	var b = Game.main.get_node_or_null("ZzzBatcher") if Game.main else null
	if b != null and "done" in b and not b.done and t < 200.0: return false
	return true

func _crowd_old() -> Node:
	for n in get_tree().root.find_children("Crowd", "Node", true, false):
		if n.get_script() and String(n.get_script().resource_path).ends_with("panic/crowd.gd"): return n
	return null

var _cw438 = null        # spike438: the walk looking for the crowd, and its instance id once seen
var _crowd_id := 0
func _crowd_visit(n: Node) -> void:
	if _crowd_id == 0 and n.name == &"Crowd" and n.get_script() and String(n.get_script().resource_path).ends_with("panic/crowd.gd"): _crowd_id = n.get_instance_id()

func _give_up() -> bool:
	set_process(false); return false

func _grid_start() -> void:
	_scan_begin()
	_scan_step(Time.get_ticks_usec() + 600000000)

## perf289: the scene walk that lists every mesh near a crowd layer, a slice a frame (about 1.5 ms; it took up to 2.8 s
## in one frame at load). Same walk order, so the same list; a node freed meanwhile is skipped.
var _scan: Array = []
var _f0 := 0
func _scan_begin() -> void:
	_t0 = Time.get_ticks_msec(); _f0 = Engine.get_process_frames()
	_scan = [Game.main]

func _scan_step(until: int) -> bool:
	var t_in := Time.get_ticks_usec()
	var st: Array = _scan
	if not _mm438.is_empty() and not _mm_more(until): return false
	while not st.is_empty() and Time.get_ticks_usec() < until:
		var n = st.pop_back()
		if not is_instance_valid(n): continue
		if n.name == "SkyWorld" or n == Game.player or n == crowd: continue
		if n is Node3D and String(n.scene_file_path).get_file().begins_with("cit_"): continue
		if n.is_in_group("bots"): continue
		if T1128.ON and T1128.passing(n): continue      # t1128: gone after the fight
		if L1130.passing(n): continue      # l1130: shots, flashes, Dodger
		if n is CollisionObject3D and not (n is StaticBody3D): continue   # things that move or get knocked about
		for c in n.get_children(): st.append(c)
		if not (n is GeometryInstance3D) or not (n as GeometryInstance3D).is_visible_in_tree(): continue
		if n is GPUParticles3D or n is CPUParticles3D or n is Label3D: continue
		var g := n as GeometryInstance3D
		if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: continue
		var mesh: Mesh = null
		var xfs: Array = []
		if g is MeshInstance3D:
			mesh = (g as MeshInstance3D).mesh; xfs = [g.global_transform]
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
			var mm := (g as MultiMeshInstance3D).multimesh
			if mm.instance_count > 4000: continue
			mesh = mm.mesh
			if not S438.ON:
				for i in (mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count): xfs.append(g.global_transform * mm.get_instance_transform(i))
		if mesh == null or _skip(g, mesh): continue
		var f: PackedVector3Array = _faces.get(mesh, PackedVector3Array())
		var ht := S438.has_tris(mesh) if (f.is_empty() and S438.ON and M319.ON and PM344.ON) else -1
		if ht >= 0:      # spike438: phonemem344 keeps only whether there are faces; that, without reading them
			f = PM344._stub if ht == 1 else PackedVector3Array(); _faces[mesh] = f
			if S438.CHECK: S438.check("clip231 has faces", (ht == 1) == (M319.faces(mesh).size() >= 3), String(mesh.resource_path))
		elif f.is_empty():
			f = M319.faces(mesh) if M319.ON else mesh.get_faces(); _faces[mesh] = preload("res://scripts/level/phonemem344/phonemem344.gd").keep(f)   # phonemem344: no faces kept from the walk; mem319: get_faces() kept a TriangleMesh in every mesh
		if f.size() < 3: continue
		var lab: AABB = mesh.get_aabb()
		if S438.ON and g is MultiMeshInstance3D:     # spike438: its instances a slice at a time (up to 4,000: 8-11 ms)
			var mm := (g as MultiMeshInstance3D).multimesh
			_mm438 = [g.get_instance_id(), mesh, lab, 0, mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count, _work.size()]
			if not _mm_more(until): break
			continue
		for xf: Transform3D in xfs:
			if absf(xf.basis.determinant()) < 1e-6: continue     # (pieces hidden by a zero scale)
			var lys := _layers_near(xf * lab)
			if not lys.is_empty(): _add_work(mesh, xf, lys)
	_cpu_us += Time.get_ticks_usec() - t_in
	_note(Time.get_ticks_usec() - t_in, "scan")
	return st.is_empty() and _mm438.is_empty()

## spike438: the rest of a multimesh's instances (the same transforms, tests and order as the list made at once);
## _mm438 = [instance id, mesh, mesh aabb, next instance, count]. true once done
var _mm438: Array = []
func _mm_more(until: int) -> bool:
	var g = instance_from_id(int(_mm438[0]))
	if g == null or not is_instance_valid(g) or not (g as MultiMeshInstance3D).multimesh: _mm438 = []; return true
	var mm := (g as MultiMeshInstance3D).multimesh
	var gx: Transform3D = (g as Node3D).global_transform
	var mesh: Mesh = _mm438[1]; var lab: AABB = _mm438[2]
	var i: int = _mm438[3]; var n: int = mini(int(_mm438[4]), mm.instance_count)
	while i < n:
		var xf := gx * mm.get_instance_transform(i)
		i += 1
		if absf(xf.basis.determinant()) >= 1e-6:
			var lys := _layers_near(xf * lab)
			if not lys.is_empty(): _add_work(mesh, xf, lys)
		if i % 64 == 0 and i < n and Time.get_ticks_usec() >= until: _mm438[3] = i; return false
	if S438.CHECK:   # the old way: every transform at once, then the same tests
		var old: Array = []
		for k in (mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count):
			var xf := (g as Node3D).global_transform * mm.get_instance_transform(k)
			if absf(xf.basis.determinant()) >= 1e-6 and not _layers_near(xf * lab).is_empty(): old.append([mesh, xf])
		S438.check("clip231 multimesh", old == _work.slice(int(_mm438[5])), "%s: %d vs %d" % [(g as Node).name, old.size(), _work.size() - int(_mm438[5])])
	_mm438 = []
	return true

## perf499: each layer's own pieces are noted as they are found (grid_step looked through every piece once a layer)
var _reach: Array = []       # layer index -> PackedInt32Array of indices into _work
func _add_work(mesh: Mesh, xf: Transform3D, lys: PackedInt32Array) -> void:
	if P499.ON and (not P495.TILES or P495.CHECK):      # (phone495's tiles keep their own lists)
		if _reach.is_empty():
			for i in crowd.layers.size(): _reach.append(PackedInt32Array())
		for li in lys: _reach[li].append(_work.size())
	_work.append([mesh, xf])

## crowd layers whose rect and height band an AABB reaches
func _layers_near(ab: AABB) -> PackedInt32Array:
	if not P499.ON: return _layers_near_old(ab)
	if _lb.size() != crowd.layers.size() * 6:      # perf499: the layers' bounds in one packed array (they never move)
		_lb.clear()
		for ly in crowd.layers:
			var r: Rect2 = ly.rect
			_lb.append_array(PackedFloat64Array([r.position.x, r.end.x, r.position.y, r.end.y, float(ly.y) + BAND_LO - 1.0, float(ly.y) + BAND_HI + 1.5]))
	var out := PackedInt32Array()
	var x0 := ab.position.x; var x1 := ab.end.x; var z0 := ab.position.z; var z1 := ab.end.z
	var k := 0
	for i in range(0, _lb.size(), 6):
		if not (x0 > _lb[i + 1] or x1 < _lb[i] or z0 > _lb[i + 3] or z1 < _lb[i + 2] or ab.end.y < _lb[i + 4] or ab.position.y > _lb[i + 5]): out.append(k)
		k += 1
	if P499.CHECK: P499.check("clip231 layers near", out == _layers_near_old(ab))
	return out

var _lb := PackedFloat64Array()
func _layers_near_old(ab: AABB) -> PackedInt32Array:
	var out := PackedInt32Array()
	for li in crowd.layers.size():
		var ly: Dictionary = crowd.layers[li]
		var r: Rect2 = ly.rect
		if ab.position.x > r.end.x or ab.end.x < r.position.x or ab.position.z > r.end.y or ab.end.z < r.position.y: continue
		if ab.end.y < float(ly.y) + BAND_LO - 1.0 or ab.position.y > float(ly.y) + BAND_HI + 1.5: continue
		out.append(li)
	return out

func _skip(g: GeometryInstance3D, mesh: Mesh) -> bool:
	var mats: Array = [g.material_override]
	for i in mesh.get_surface_count():
		mats.append(mesh.surface_get_material(i))
		if g is MeshInstance3D: mats.append((g as MeshInstance3D).get_surface_override_material(i))
	for m in mats:
		if m is ShaderMaterial and (m as ShaderMaterial).shader:
			var f := String((m as ShaderMaterial).shader.resource_path).get_file()
			for k in SKIP_SHADERS: if f.contains(k): return true
		if m is BaseMaterial3D and (m as BaseMaterial3D).transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: return true
	var nm := String(g.name).to_lower()
	for k in SKIP_NAMES: if nm.contains(k): return true
	return false

## a slice of work a frame (about 1.5 ms; `--clip231-now` does it all at once, for tests). First every mesh
## near a crowd layer goes into a physics space of clip231's own as a triangle shape (C++ does the heavy
## lifting), then every walkable cell is asked whether any of those triangles crosses the box from BAND_LO to
## BAND_HI above its floor (0.8 m wide, so a cell is only blocked when the thing is well inside it).
## True when done and the grids are rebuilt.
func _grid_step() -> bool:
	if not _o866 and PM344.ON: _o866 = true; O866.begin(self)
	if preload("res://scripts/level/phonemem344/phonemem344.gd").ON: return preload("res://scripts/level/phonemem344/phonemem344.gd").grid_step(self)   # phonemem344: one crowd layer at a time
	if _cells_done: return _grid_tail()
	var lys: Array = crowd.layers
	var t_in := Time.get_ticks_usec()
	var until := t_in + (600000000 if _a.has("--clip231-now") else 1500)
	if not _space.is_valid():
		_space = PhysicsServer3D.space_create(); PhysicsServer3D.space_set_active(_space, true)
	while Time.get_ticks_usec() < until and _wi < _work.size():
		var t_op := Time.get_ticks_usec()
		var w: Array = _work[_wi]; _wi += 1
		var mesh: Mesh = w[0]
		var sh: Shape3D = _shapes.get(mesh)
		if sh == null:
			var cs := ConcavePolygonShape3D.new(); cs.backface_collision = true
			cs.set_faces(_faces[mesh]); sh = cs; _shapes[mesh] = sh
		# up to 128 shapes share one static body: Jolt's space holds 10240 bodies at most
		# (perf289: 16 a body when sliced; a body of 128 joining the space took up to 0.23 s in one go)
		if _cur_n >= (16 if P289.ON else 128) or not _cur.is_valid():
			if _cur.is_valid(): PhysicsServer3D.body_set_space(_cur, _space)
			_cur = PhysicsServer3D.body_create(); _cur_n = 0
			PhysicsServer3D.body_set_mode(_cur, PhysicsServer3D.BODY_MODE_STATIC)
			_bodies.append(_cur)
		PhysicsServer3D.body_add_shape(_cur, sh.get_rid(), w[1])
		_cur_n += 1
		if log_on and Time.get_ticks_usec() - t_op > _max_op: _max_op = Time.get_ticks_usec() - t_op; _max_what = "build %s, %d faces" % [w[0].resource_path.get_file(), (_faces.get(w[0], PackedVector3Array()) as PackedVector3Array).size() / 3]
	if _wi >= _work.size() and _cur.is_valid():
		PhysicsServer3D.body_set_space(_cur, _space); _cur = RID()
	if _wi < _work.size():
		_cpu_us += Time.get_ticks_usec() - t_in; _note(Time.get_ticks_usec() - t_in, "build"); return false
	if _q == null:
		_faces.clear()
		_wait_frames += 1
		if _wait_frames < 3:
			_cpu_us += Time.get_ticks_usec() - t_in; return false      # (let a physics step settle the new bodies before asking)
		var bx := BoxShape3D.new(); bx.size = Vector3(0.8, BAND_HI - BAND_LO, 0.8)
		_q = PhysicsShapeQueryParameters3D.new(); _q.shape = bx; _q.collide_with_areas = false
	var ds := PhysicsServer3D.space_get_direct_state(_space)
	while Time.get_ticks_usec() < until and _li < lys.size():
		var ly: Dictionary = lys[_li]
		var n: int = int(ly.w) * int(ly.h)
		var r: Rect2 = ly.rect
		var w: int = ly.w
		while _ci < n and Time.get_ticks_usec() < until:
			var ci := _ci; _ci += 1
			if ly.walk[ci] == 0: continue
			var cx := ci % w; var cz := ci / w
			_q.transform = Transform3D(Basis(), Vector3(r.position.x + cx + 0.5, float(ly.hgt[ci]) + (BAND_LO + BAND_HI) * 0.5, r.position.y + cz + 0.5))
			if ds.intersect_shape(_q, 1).is_empty(): continue
			_hit_cells.append(Vector2i(_li, ci))
		if _ci >= n: _li += 1; _ci = 0
	_cpu_us += Time.get_ticks_usec() - t_in
	_note(Time.get_ticks_usec() - t_in, "cells")
	if _li < lys.size(): return false
	_cells_done = true
	for b in _bodies: PhysicsServer3D.free_rid(b)
	_bodies.clear(); _shapes.clear()
	PhysicsServer3D.free_rid(_space); _space = RID()
	for h: Vector2i in _hit_cells:
		if not _by_layer.has(h.x): _by_layer[h.x] = PackedInt32Array()
		_by_layer[h.x].append(h.y)
		_blocked[h.x] = int(_blocked.get(h.x, 0)) + 1
	_fin = _blocked.keys()
	if not P289.ON or _a.has("--clip231-now"):
		_fin_layers(_fin.size()); return _grid_tail()
	return false

## after the cells: rebuild the layers, then move the people (true when all done)
func _grid_tail() -> bool:
	var lys: Array = crowd.layers
	# perf289: the layers' path grids are rebuilt one a frame (all at once took 0.3 s); each layer's cells are blocked
	# just before its own rebuild, so a layer is never half new
	if _fin_layers(1) > 0: return false
	# people already standing in a cell that just got blocked step out of it; walkers look for a new path
	var moved := 0
	for p in crowd.people:
		if not _blocked.has(int(p.layer)) or p.state == "gone" or p.state == "queue": continue
		if L1083.at_spot(p): continue
		var ly: Dictionary = lys[p.layer]
		if crowd._walk_at(ly, crowd._cell(ly, p.pos)) == 0:
			var c: Vector2i = crowd._nearest_walk(ly, p.pos)
			if c.x >= 0 and not preload("res://scripts/level/l998/l998.gd").walks_out(crowd, p):   # l998
				var w: Vector3 = crowd._world(ly, c)
				p.pos = Vector3(w.x, p.pos.y, w.z); p.node.position = p.pos; moved += 1
		if p.state == "walk": p.want_path = true
	if log_on: print("[clip231] crowd: %d people stepped out of blocked cells" % moved)
	if log_on: print("[clip231] grid hash %s" % _grid_hash(lys))
	if log_on: print("[clip231] crowd grid at %.1f s: %d meshes sampled, cells blocked per layer %s, %d ms (%d ms of work, longest frame %.1f ms in %s; longest step %.1f ms, %s)" % [Time.get_ticks_msec() / 1000.0, _work.size(), _blocked, Time.get_ticks_msec() - _t0, _cpu_us / 1000, _max_us / 1000.0, _max_ph, _max_op / 1000.0, _max_what])
	if log_on: print("[clip231] crowd grid took %d frames, %d of them over 2 ms" % [Engine.get_process_frames() - _f0, _over])
	if O638.ON: O638.let_go(_work); _work = []      # o638: some 100,000 little lists, freed a few a frame
	_work.clear(); _hit_cells.clear(); _reach.clear()
	return true

var _cells_done := false
var _by_layer := {}         # layer index -> cells to block
var _fin: Array = []        # layers still to rebuild
var _max_us := 0
var _max_ph := ""
var _max_op := 0            # the longest single step inside a slice (us) and what it was
var _max_what := ""
var _over := 0              # frames whose slice took over 2 ms
func _note(us: int, ph: String) -> void:
	if us > 2000: _over += 1
	if us > _max_us: _max_us = us; _max_ph = ph
const S447 := preload("res://scripts/level/spike447/spike447.gd")
var _rb447 = null                       # spike447: the layer being rebuilt (its own copy of the grid till it is done)
var _rb447_before := PackedByteArray()  # (--spike447-check: that layer's walk grid before)
## block and rebuild up to `k` layers; the number still left
func _fin_layers(k: int) -> int:
	var t_in := Time.get_ticks_usec()
	var lys: Array = crowd.layers
	var until := t_in + (600000000 if _a.has("--clip231-now") else S447.SLICE_US)
	while k > 0 and not _fin.is_empty() and P495.sliced(crowd):    # spike447: a layer's rebuild a slice a frame
		if _rb447 == null:
			_rb447 = P495.rebuild(crowd, lys[int(_fin[0])], _by_layer[int(_fin[0])])
			if S447.CHECK: _rb447_before = (lys[int(_fin[0])].walk as PackedByteArray).duplicate()
		if not (_rb447 as S447.Rebuild).step(until): break
		(_rb447 as S447.Rebuild).apply(); _rb447 = null
		k -= 1
		var li: int = _fin.pop_front()
		if S447.CHECK and not crowd._m89: S447.check("clip231 layer rebuild", S447.same_layer(crowd, _rb447_before, _by_layer[li], lys[li]), "layer %d" % li)
		if P289.ON and not _fin.is_empty(): _repath_layer(li)
	while k > 0 and not _fin.is_empty() and not (P495.sliced(crowd)):
		k -= 1
		var li: int = _fin.pop_front()
		var ly: Dictionary = lys[li]
		for ci in _by_layer[li]: ly.walk[ci] = 0
		ly.astar = null
		crowd._finish_layer(ly)
		if P289.ON and not _fin.is_empty(): _repath_layer(li)   # (fix-back: the other layers wait a frame or more)
	_cpu_us += Time.get_ticks_usec() - t_in
	_note(Time.get_ticks_usec() - t_in, "rebuild")
	return _fin.size()

## perf289 fix-back: with one layer rebuilt a frame, walkers on a layer that just got its blocked cells kept their old
## paths through those cells until the last layer was done (crowd145-test: a few hundred path points on blocked cells).
## Now, right after a layer's rebuild, its people step out of blocked cells and its walkers ask for a new path, as
## _grid_tail does for every layer at the end.
func _repath_layer(li: int) -> void:
	var ly: Dictionary = crowd.layers[li]
	for p in crowd.people:
		if int(p.layer) != li or p.state == "gone" or p.state == "queue": continue
		if L1083.at_spot(p): continue
		if crowd._walk_at(ly, crowd._cell(ly, p.pos)) == 0:
			var c: Vector2i = crowd._nearest_walk(ly, p.pos)
			if c.x >= 0 and not preload("res://scripts/level/l998/l998.gd").walks_out(crowd, p):   # l998
				var w: Vector3 = crowd._world(ly, c)
				p.pos = Vector3(w.x, p.pos.y, w.z); p.node.position = p.pos
		if p.state == "walk": p.want_path = true

# ---------------------------------------------------------------- debugging
## (log) one hash of every layer's walk grid: the same grid before and after a change to how the work is sliced
func _grid_hash(lys: Array) -> String:
	var ctx := HashingContext.new(); ctx.start(HashingContext.HASH_MD5)
	for ly in lys: ctx.update(PackedByteArray(ly.walk))
	return ctx.finish().hex_encode()

var _wt := 0.0
## `--clip231-watch=x,z`: every 5 s, the crowd people within 4 m of that point (state, cell, path)
func _watch(dt: float) -> void:
	_wt += dt
	if _wt < 5.0: return
	_wt = 0.0
	var at := Vector2.ZERO
	for x in _a:
		if String(x).begins_with("--clip231-watch="):
			var f := String(x).substr(16).split_floats(","); at = Vector2(f[0], f[1])
	for p in crowd.people:
		var q: Vector3 = p.pos
		if Vector2(q.x, q.z).distance_to(at) > 4.0: continue
		var ly: Dictionary = crowd.layers[p.layer]
		var c: Vector2i = crowd._cell(ly, q)
		print("[clip231] watch %s %s layer %d cell %s walk %d hgt %.2f path %d/%d role %s vis %s" % [q.snapped(Vector3.ONE * 0.1), p.state, p.layer, c, crowd._walk_at(ly, c), float(ly.hgt[c.y * int(ly.w) + c.x]) if c.x >= 0 and c.y >= 0 and c.x < int(ly.w) and c.y < int(ly.h) else -99.0, p.pi, p.path.size(), p.role, p.node.visible])
