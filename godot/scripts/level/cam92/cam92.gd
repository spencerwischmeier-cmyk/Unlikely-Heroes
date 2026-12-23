extends RefCounted
## cam92: the follow camera and scenery (off with `--no-cam92`; `--cam92-test` checks it, scripts/level/cam92/cam92_test.gd).
## Used by scripts/camera_rig.gd. The beta playthrough showed the camera blocked by walls, market stalls and plants in the
## Junkyard and Dock Plaza fights, and pointing at the sky once the Plaza was cleared.
##  - SMALL SCENERY (a stall, a planter, a crate stack, a lamp post, a low wall) never pushes the boom in: every ~0.2 s the
##    solid bodies near the pivot are sorted once (cached by body, from the physics server's own shape data, no node access)
##    into "walls" (big: the boom still pulls in, smoothly, as before) and "props" (small or thin, the boom ignores them)
##  - a prop that stands between the lens and Vesk is hidden (at most 8 at once, after a
##    dwell of ~0.1 s so a prop the view just brushes past doesn't flicker; the compatibility renderer has no instance
##    transparency) and comes back as soon as the view is clear; the line is checked 20 times a second
##  - cam98 (off with `--no-cam98`, the cam92 behaviour above stays): poles, posts, flag poles, potted plants (also a bit larger
##    than a stall) count as props; a one-off, time-sliced scan of the level finds VISUAL-ONLY ones (no collider: a bonsai's
##    canopy, a flag pole, a bunting post; never anything named like a sign) and keeps their world boxes; those near the pivot
##    are tested against the sight line (box vs segment) and hidden through the same fade; every hide needs the line blocked for
##    ~0.1 s and then lasts at least ~0.7 s (no flicker); the wide "soft" probe ignores bodies under 1.3 m (kerbs, the fountain
##    rim) and uses a thinner probe when it brushes a thin corner close up (the hard probe and the sight line are unchanged)
##  - nothing is allocated per frame: the lists, the queries and the per-prop mesh lists are cached
const R := 7.5
const WORDS := ["pole", "post", "bonsai", "plant", "potted", "grass", "tuft", "fern", "bush", "shrub", "cactus", "bunting", "lifering"]
static var _on98 := -1
static var _reg: Array = []          # cam98: visual-only occluders { ms, box, c } (static, found once per run)
static var _stk: Array = []
static var _scan_i := 0              # 0 not started, 1 scanning, 2 done
var _near: Array = []                # the registry entries near the pivot (refreshed with `merged`)
var _chk := 0
var merged_soft: Array[RID] = []     # `merged` plus the low bodies (the wide probe ignores them)
var _lows: Dictionary = {}           # RID -> true for a body under 1.3 m high
var _low_now := false
var _cbox := AABB()
var _lq := PhysicsShapeQueryParameters3D.new()
var _lball := SphereShape3D.new()
var _tx: Array[RID] = []
var _soft2 := SphereShape3D.new()
var base_n := -1
var merged: Array[RID] = []
var _props: Dictionary = {}          # RID -> bool (true: prop), filled as bodies are met
var _meshes: Dictionary = {}         # RID -> Array of GeometryInstance3D (cached) for props that got in the way
var _q := PhysicsShapeQueryParameters3D.new()
var _ball := SphereShape3D.new()
const W723 := preload("res://scripts/level/w723/w723.gd")
var _rq := PhysicsRayQueryParameters3D.new()
var _fx: Array[RID] = []
var _t := 0.0
var _ft := 0.0
var _act: Array = []                 # active fades: { rid, ms, k, hold }
var _ent: Dictionary = {}            # RID -> the fade entry (alive for the whole run, reused)
var _hs := 0
var stats := {props = 0, walls = 0, faded = 0}

func _init() -> void:
	_ball.radius = R
	_soft2.radius = 0.55
	_lball.radius = 0.6; _lq.shape = _lball; _lq.collision_mask = 1
	_reg_reset()
	_q.shape = _ball; _q.collision_mask = 1;
	_rq.collision_mask = 1

static func on98() -> bool:
	if _on98 < 0: _on98 = 0 if OS.get_cmdline_user_args().has("--no-cam98") else 1
	return _on98 == 1

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-cam92")

## the exclude list the boom and sight lines use: `base` (Vesk, bots) plus every small prop near the pivot
func excl(dt: float, rig: Node3D, base: Array[RID]) -> Array[RID]:
	_t -= dt
	if _t > 0.0 and base_n == base.size(): return merged
	_t = 0.2; base_n = base.size()
	_q.transform = Transform3D(Basis(), rig.pitch_node.global_position)
	_q.exclude = base
	var hits := rig.get_world_3d().direct_space_state.intersect_shape(_q, 160 if W723.F758 else 64)      # f758: 67-72 bodies on the mast's crown, and a prop left out counts as a wall
	merged.clear(); preload("res://scripts/level/phys498/phys498.gd").refills += 1     # phys498: (the lists are filled again in place)
	merged.append_array(base)
	_budget = 6
	var c98 := on98()
	if c98:
		merged_soft.clear()
		_near.clear()
	for h in hits:
		var rid: RID = h.rid
		if is_prop(rid, h.collider): merged.append(rid)
		elif c98 and _lows.has(rid): merged_soft.append(rid)
	if c98:
		var pv: Vector3 = rig.pitch_node.global_position
		for e in _reg:
			if _near.size() < 16 and (e.c as Vector3).distance_squared_to(pv) < 196.0: _near.append(e)
		var n0 := merged.size()
		var n1 := merged_soft.size()
		for i in n1: merged.append(merged_soft[i])
		merged_soft.clear()
		for i in merged.size(): merged_soft.append(merged[i])
		merged.resize(n0)       # (soft = props + low bodies; hard = props only)
	return merged

## cam98: the exclude list for the wide probe (props plus low kerbs)
func soft_ex() -> Array[RID]:
	return merged_soft if on98() else merged

## cam98: the wide probe touched something `sl` m out; close up, a thinner probe decides (a thin corner doesn't fill the lens)
func relax(rig: Node3D, q: PhysicsShapeQueryParameters3D, want: float, sl: float) -> float:
	if not on98() or sl >= 2.8: return sl
	var sh := q.shape
	q.shape = _soft2
	var r := rig.get_world_3d().direct_space_state.cast_motion(q)
	q.shape = sh
	if r.size() == 0: return sl
	return maxf(sl, want * r[0])

var _budget := 6

## small or thin static scenery whose looks can be hidden (cached): a prop is never solid to the camera.
## A body not yet sorted counts as a wall for now (a few new bodies are sorted per refresh).
func is_prop(rid: RID, node: Object) -> bool:
	if _props.has(rid): return _props[rid]
	if _budget <= 0: return false
	_budget -= 1
	var r := _classify(rid, node)
	if r:
		var ms := _find(node)
		if ms.is_empty(): r = false
		else: preload("res://scripts/level/g659/g659.gd").join(ms); _ent[rid] = {ms = ms, k = 0.0, hold = 0.0, on = false, dw = 0.0, stamp = -9, box = _cbox.grow(0.3)}
	_props[rid] = r
	if r: stats.props += 1
	else: stats.walls += 1
	return r

## the meshes that draw this body: its own, or (a model holder / a stall group) its siblings'; none for a body in a big
## shared group (a batched multimesh can't be hidden one piece at a time)
func _find(node: Object) -> Array:
	var ms: Array = []
	if not (node is Node3D): return ms
	var nd := node as Node3D
	if preload("res://scripts/level/cam293/cam293.gd").structural(nd, _cbox): return ms     # cam293: a tall piece of a merged structure (the plaza arch pillars) is a wall
	_collect(nd, ms, 0)
	if ms.is_empty():
		var p := nd.get_parent()
		if p is GeometryInstance3D and not preload("res://scripts/level/cam293/cam293.gd").empty_parent(p): ms.append(p)     # cam293: a merged-away parent draws nothing
		elif p is Node3D and p.get_child_count() <= 12:
			var c := nd.global_position
			for ch in p.get_children():
				if ch != nd: _collect(ch, ms, 0)
			for i in range(ms.size() - 1, -1, -1):
				var g := ms[i] as GeometryInstance3D
				if g.global_position.distance_to(c) > 4.0 or g.get_aabb().size.length() > 8.0: ms.remove_at(i)
	return ms

## put every prop back (tests)
func _reg_reset() -> void:
	for e in _reg:
		e.k = 0.0; e.hold = 0.0; e.on = false; e.dw = 0.0; e.stamp = -9
		for m in e.ms: if is_instance_valid(m): (m as Node3D).visible = true

func reset() -> void:
	_reg_reset()
	for e in _ent.values():
		for m in e.ms:
			if is_instance_valid(m): (m as Node3D).visible = true
	_act.clear()

func _collect(n: Node, out: Array, depth: int) -> void:
	if out.size() >= 24: return
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null: out.append(n)
	if depth < 3:
		for ch in n.get_children(): _collect(ch, out, depth + 1)

func _classify(rid: RID, node: Object = null) -> bool:
	var ps := PhysicsServer3D
	if ps.body_get_mode(rid) != PhysicsServer3D.BODY_MODE_STATIC: return false
	var n := ps.body_get_shape_count(rid)
	if n == 0 or n > 6: return false
	var bt: Transform3D = ps.body_get_state(rid, PhysicsServer3D.BODY_STATE_TRANSFORM)
	var lo := Vector3(INF, INF, INF); var hi := -lo
	for i in n:
		var sh := ps.body_get_shape(rid, i)
		var he := Vector3.ZERO
		var d = ps.shape_get_data(sh)
		match ps.shape_get_type(sh):
			PhysicsServer3D.SHAPE_BOX: he = d
			PhysicsServer3D.SHAPE_SPHERE: he = Vector3(d, d, d)
			PhysicsServer3D.SHAPE_CYLINDER: he = Vector3(d.radius, d.height * 0.5, d.radius)
			PhysicsServer3D.SHAPE_CAPSULE: he = Vector3(d.radius, d.height * 0.5, d.radius)
			_: return false
		var st: Transform3D = bt * ps.body_get_shape_transform(rid, i)
		var b := st.basis
		var w := Vector3(absf(b.x.x) * he.x + absf(b.y.x) * he.y + absf(b.z.x) * he.z,
			absf(b.x.y) * he.x + absf(b.y.y) * he.y + absf(b.z.y) * he.z,
			absf(b.x.z) * he.x + absf(b.y.z) * he.y + absf(b.z.z) * he.z)
		lo = lo.min(st.origin - w); hi = hi.max(st.origin + w)
	var s := hi - lo
	_cbox = AABB(lo, s)
	var horiz := maxf(s.x, s.z); var thin := minf(s.x, s.z)
	if on98():
		if s.y <= 1.3: _lows[rid] = true
		if horiz <= 1.3 and s.y <= 14.0: return true       # cam98: a thick pole, a post, a flag pole
		if node is Node and _named(node as Node) and horiz <= 5.5 and s.y <= 14.0: return true   # a big potted plant, a bunting post
	if horiz <= 3.4 and s.y <= 4.0: return true       # a stall, a planter, a crate stack, a barrel
	if s.x <= 0.6 and s.z <= 0.6 and s.y <= 9.0: return true   # a lamp post or a pole
	if s.y <= 1.4 and thin <= 0.8 and horiz <= 12.0: return true   # a low wall or kerb
	return false

## cam98: a node whose name (or its parent's) says pole / post / plant ... and not sign
static func _named(n: Node) -> bool:
	var p: Node = n
	for i in 3:
		if p == null or p == Game.level: break
		var nm := (String(p.name) + p.scene_file_path).to_lower()
		if nm.contains("sign") or nm.contains("poster") or nm.contains("label"): return false
		for w in WORDS:
			if nm.contains(w): return true
		p = p.get_parent()
	return false

## cam98: walk the level once (time-sliced, ~250 nodes per call) for visual-only poles / plants; their world boxes go in `_reg`
func scan(budget := 250, n_all := false) -> void:
	if _scan_i == 2 or Game.level == null: return
	if _scan_i == 0:
		_scan_i = 1; _stk.clear(); _stk.append(Game.level)
	var left := 1000000 if n_all else budget
	while left > 0 and not _stk.is_empty():
		left -= 1
		var n = _stk.pop_back()
		if not is_instance_valid(n): continue
		if n is CollisionObject3D or n is Label3D or n is Light3D or n is MultiMeshInstance3D: continue
		if n is Node3D:
			var raw := String(n.name)
			if not (raw.begins_with("@") and n.scene_file_path == "") and _named_one(n as Node3D):
				_reg_add(n as Node3D)
				continue
		for i in n.get_child_count(): _stk.append(n.get_child(i))
	if _stk.is_empty(): _scan_i = 2

func _named_one(n: Node3D) -> bool:
	var nm := (String(n.name) + n.scene_file_path).to_lower()
	if nm.contains("sign") or nm.contains("poster") or nm.contains("label"): return false
	for w in WORDS:
		if nm.contains(w): return true
	return false

func _reg_add(n: Node3D) -> void:
	if n.get_child_count() > 12 or not n.is_inside_tree(): return
	for a in [n, n.get_parent()]:       # (no sign anywhere up the chain)
		if a != null and a != Game.level and String(a.name).to_lower().contains("sign"): return
	if not n.find_children("*", "CollisionObject3D", true, false).is_empty(): return    # (has a body: the physics path hides it)
	var ms: Array = []
	_collect(n, ms, 0)
	if ms.is_empty(): return
	var box := AABB(); var first := true
	for m in ms:
		var mi := m as MeshInstance3D
		if mi.get_parent() is Label3D or mi.is_in_group("sign"): return
		var b: AABB = mi.global_transform * mi.get_aabb()
		box = b if first else box.merge(b); first = false
	if maxf(box.size.x, box.size.z) > 5.5 or box.size.y > 14.0 or box.size.y < 0.6: return
	for e in _reg: if e.n == n: return
	_reg.append({n = n, ms = ms, box = box.grow(0.2), c = box.get_center(), k = 0.0, hold = 0.0, on = false, dw = 0.0, stamp = -9})

## cam98 (tests): the visual-only entries whose box the segment crosses
func vis_blocking(a: Vector3, b: Vector3) -> Array:
	var out: Array = []
	for e in _reg:
		if e.box.has_point(a) or e.box.intersects_segment(a, b) != null: out.append(e)
	return out

## 20 times a second: props between the lens and Vesk's chest / head fade out, the rest fade back
func fade(dt: float, rig: Node3D, target: Node3D) -> void:
	# cam110: the lens as it will be drawn this frame (the camera node only follows in the physics step)
	var lens: Vector3 = rig.pitch_node.global_transform * Vector3(0, 0, rig.arm.spring_length)
	if on98():
		# a prop the lens is in (or within 0.6 m of) goes at once, no dwell; it is not let back while the lens is in its box
		_tx.clear(); _tx.append(target.get_rid())      # (breakable crates are in `targets`, which the boom's casts skip: a lens inside one must still hide it)
		_lq.transform = Transform3D(Basis(), lens); _lq.exclude = _tx
		_budget = 4
		for h in rig.get_world_3d().direct_space_state.intersect_shape(_lq, 4):
			var hr: RID = h.rid
			if is_prop(hr, h.collider): _force(_ent[hr])
		for e in _near:
			if e.box.has_point(lens) or (e.k < 0.4 and e.box.intersects_segment(lens, lens - rig.camera.global_basis.z * 0.3) != null): _force(e)   # (also a box 0.3 m dead ahead of the lens)
	_ft -= dt
	if _ft <= 0.0:
		_ft = 0.05
		_hs = 1 - _hs
		_chk += 1
		if preload("res://scripts/level/reload410/reload410.gd").new_level("cam92", Game.level): _scan_i = 0; _reg.clear()   # reload410: a new level (Quit to Title) gets its own scan
		if _scan_i != 2 and on98(): scan()
		var from: Vector3 = lens if on98() else rig.camera.global_position
		var to: Vector3 = target.global_position + Vector3(0, 1.0 if _hs == 0 else 1.6, 0)
		var space := rig.get_world_3d().direct_space_state
		_budget = 4
		_fx.clear(); _fx.append(target.get_rid())      # (breakable crates and barrels fade too; a bot in the way just ends the check)
		_rq.from = from; _rq.to = to
		for i in 4:
			_rq.exclude = _fx
			var h := space.intersect_ray(_rq)
			if h.is_empty(): break
			var rid: RID = h.rid
			if not is_prop(rid, h.collider): break
			_want(_ent[rid])
			_fx.append(rid)
		if on98():
			for e in _near:
				if e.box.has_point(from) or e.box.intersects_segment(from, to) != null: _want(e)
	# ease every active fade (a handful at most)
	var i := _act.size() - 1
	while i >= 0:
		var e: Dictionary = _act[i]
		e.hold -= dt
		if e.hold <= 0.0 and e.get("box") != null and e.box.has_point(lens) and on98(): e.hold = 0.15
		var goal := 0.8 if e.hold > 0.0 else 0.0
		e.k = lerpf(e.k, goal, 1.0 - exp(-(9.0 if goal > e.k else 5.0) * dt))
		var gone: bool = goal == 0.0 and e.k < 0.02
		if gone: e.k = 0.0
		for m in e.ms: if is_instance_valid(m): (m as Node3D).visible = not (e.k > 0.4)
		if gone:
			e.on = false
			_act[i] = _act[_act.size() - 1]; _act.pop_back()
		i -= 1
	stats.faded = _act.size()
	preload("res://scripts/level/cam497/cam497.gd").held(_act)       # cam497: the dressing on a hidden prop goes with it

func _force(e: Dictionary) -> void:
	e.hold = maxf(e.hold, 0.7)
	if e.on:
		# already fading in (the sight line caught it a beat ago) but still drawn: the lens is in it now, so it goes at once
		if e.k < 0.4:
			e.k = 0.9
			for m in e.ms: if is_instance_valid(m): (m as Node3D).visible = false
		return
	e.on = true; e.k = maxf(e.k, 0.9); e.dw = 0.1; e.stamp = _chk
	for m in e.ms: if is_instance_valid(m): (m as Node3D).visible = false
	_act.append(e)

func _want(e: Dictionary) -> void:
	e.hold = maxf(e.hold, 0.35)
	if e.on: return
	# cam98: the line must stay blocked ~0.1 s (two checks) before the prop goes, and it then stays hidden for 0.7 s
	if on98():
		e.dw = (e.dw + 0.05) if e.stamp >= _chk - 2 else 0.05
		e.stamp = _chk
		if e.dw < 0.1 or _act.size() >= 8: return
		e.hold = 0.7
	elif _act.size() >= 8: return
	e.on = true
	_act.append(e)
