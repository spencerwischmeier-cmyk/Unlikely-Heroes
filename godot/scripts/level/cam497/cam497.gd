extends RefCounted
## cam497 (`--no-cam497` = off; PC / web, like cam92 and cam146 it hangs on): a prop the camera has taken away takes its dressing with it.
## cam92 hides small scenery and cam146 blocks when they stand between the lens and Vesk. The dressing passes (look52, look64, env361 and
## later kits) lay tarps, straps, vents and pipes on those same props as multimesh pieces of their own. cam146 took look64's along (look272),
## cam92 none, and nobody the other kits': the crate pile went, and its tarp stayed hanging in front of the lens.
##   held()  cam92.fade, last line: the pieces on every prop it holds hidden, counted through look272 so the two can hide the same one
##   with()  cam146._touch: the other kits' pieces on a block it hides, added to look64's
## Only a piece that lies wholly on the prop goes (its box inside the prop's, a little grown); a pipe running past or a floor stain stays.
const L272 := preload("res://scripts/level/look272/look272.gd")
const Device := preload("res://scripts/device.gd")
const ROOTS := ["Look52", "Look64", "Env361", "Env422", "Env451", "Env477"]
const Lens573 := preload("res://scripts/level/lens573/lens573.gd")      # what stands on a piece that goes, goes too
const CELL := 4.0
const SIDE := 0.15
const OVER := 0.9            # m above the prop's top: what stands on it
static var ON: bool = L272.ON and not Device.phone() and not OS.get_cmdline_user_args().has("--no-cam497")
static var _idx := {}        # Vector2i cell -> [[multimesh node, i, xf, box]] (look272's entries)
static var _lvl := 0
static var _held: Array = [] # [cam92 entry, pieces]

static func held(act: Array) -> void:
	if not ON or (act.is_empty() and _held.is_empty()): return
	for i in range(_held.size() - 1, -1, -1):
		var e: Dictionary = _held[i][0]
		if e.k > 0.4 and _in(act, e): continue
		L272.set_hidden(_held[i][1], false)
		_held.remove_at(i)
	for e in act:
		if e.k <= 0.4 or e.get("box") == null or _holds(e): continue
		var ps := Lens573.whole(_on(e.box), _idx, CELL)
		L272.set_hidden(ps, true)
		_held.append([e, ps])

static func with(box: AABB, l64: Array) -> Array:
	if not ON: return l64
	var have := {}
	for it in l64: have["%d:%d" % [(it[0] as Object).get_instance_id(), it[1]]] = true
	for it in _on(box.grow(0.2)):
		if not have.has("%d:%d" % [(it[0] as Object).get_instance_id(), it[1]]): l64.append(it)
	return Lens573.whole(l64, _idx, CELL)

static func _in(act: Array, e: Dictionary) -> bool:
	for x in act: if is_same(x, e): return true
	return false

static func _holds(e: Dictionary) -> bool:
	for h in _held: if is_same(h[0], e): return true
	return false

static func _on(box: AABB) -> Array:
	var out: Array = []
	var L = Game.level
	if L == null: return out
	if L.get_instance_id() != _lvl: _index(L)
	var g := AABB(box.position - Vector3(SIDE, 0, SIDE), box.size + Vector3(SIDE * 2.0, OVER, SIDE * 2.0))
	for x in range(floori(g.position.x / CELL), floori(g.end.x / CELL) + 1):
		for z in range(floori(g.position.z / CELL), floori(g.end.z / CELL) + 1):
			for it in _idx.get(Vector2i(x, z), []):
				if is_instance_valid(it[0]) and g.encloses(it[3]) and (it[3] as AABB).end.y > box.position.y + 0.45: out.append(it)
	return out

static func _index(L: Node) -> void:
	_lvl = L.get_instance_id(); _idx = {}; _held.clear()
	for r in L.get_children():
		var nm := String(r.name)
		if not ROOTS.any(func(w): return nm.begins_with(w)): continue
		for mi in r.get_children():
			if not (mi is MultiMeshInstance3D) or (mi as MultiMeshInstance3D).multimesh == null or (mi as MultiMeshInstance3D).multimesh.mesh == null: continue
			var mm := (mi as MultiMeshInstance3D).multimesh
			var ma := mm.mesh.get_aabb(); var gx := (mi as Node3D).global_transform
			var xs = mi.get_meta("xforms") if mi.has_meta("xforms") else null
			for i in mm.instance_count:
				var xf: Transform3D = xs[i] if xs is Array and i < (xs as Array).size() else mm.get_instance_transform(i)
				if absf(xf.basis.determinant()) < 1e-9: continue        # (hidden already when this runs: look272 has it)
				var ab: AABB = (gx * xf) * ma
				var k := Vector2i(floori(ab.get_center().x / CELL), floori(ab.get_center().z / CELL))
				if not _idx.has(k): _idx[k] = []
				_idx[k].append([mi, i, xf, ab])
