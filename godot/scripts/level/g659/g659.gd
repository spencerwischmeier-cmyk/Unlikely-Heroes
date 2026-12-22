extends RefCounted
## g659: a door the camera takes away goes whole. PC only; `--no-g659` = off.
## The camera passes hide what fills the lens through lens_hide.gd, body by body. A roll-up door's body is on its slab alone, so close to
## a shut bay of Depot 7 the slab went and its ribs, kick plate, foot and handles stayed hanging in the doorway. A door told to this file
## is one unit: whatever hides or shows its slab does the same to
##   - everything drawn under the door's own node (it rolls up with the slab), and
##   - the frame round the opening (posts, lintel, guides, bolts, lamp), only while the door is down: with the door rolled up, the lens
##     passing under the slab must not take the doorway away.
## Two more were split the same way: a red gate's posts left their bands, cap and lamp standing (pick505's trim is a mesh of its own), and
## the bank's vault door left its bar and padlock in the air. cam92 hides those too, so it asks here as well (join).
## Only what is drawn: colliders, the door's motion and the camera's own rules are untouched. lens_hide counts, so another pass can
## have a part of the frame hidden at the same time.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g659") and preload("res://scripts/device.gd").tier() == "pc"
static var _doors := {}      # slab id -> { node: id, y: height when shut, frame: [ids] } (ids, never nodes)
static var _with := {}       # mesh id -> [ids of the nodes that go with it]
static var _pairs := {}      # mesh id -> [node id, node id, where each stands when shut]
static var _gone := {}       # slab id -> [the ids each hide took along] (a show gives back exactly those)

## a door just built: `slab` carries the body, everything of the door hangs under `node`
static func door(node: Node3D, slab: MeshInstance3D) -> void:
	if not ON: return
	_tidy()
	_doors[slab.get_instance_id()] = { node = node.get_instance_id(), y = node.position.y, frame = [] }

## the frame of the door at `at`: the children L got from number `from` on. A note keeps the static batcher from merging them away.
static func frame(L: Node3D, from: int, at: Vector3) -> void:
	if not ON: return
	for d in _doors.values():
		var n := instance_from_id(d.node) as Node3D
		if n == null or n.get_parent() != L or n.position.distance_to(at) > 0.5: continue
		for i in range(from, L.get_child_count()):
			for m in _drawn(L.get_child(i)):
				m.set_meta(&"g659", true); d.frame.append(m.get_instance_id())

## `mesh` draws a body; `nodes` stand on it and go when it goes
static func with(mesh: MeshInstance3D, nodes: Array) -> void:
	if not ON or mesh == null: return
	_tidy()
	var ids := {}
	for n in nodes:
		ids[n.get_instance_id()] = true
		for m in _drawn(n): ids[m.get_instance_id()] = true      # (by name too: cam254 moves the padlock's shackle under the door's body)
	_with[mesh.get_instance_id()] = ids.keys()

## g663: two leaves of one gate, as they stand shut: hide one and the other goes too, while both are still there
static func pair(a: Node3D, b: Node3D) -> void:
	if not ON: return
	_tidy()
	for n in [a, b]:
		var ms := _drawn(n)
		if not ms.is_empty(): _pairs[ms[0].get_instance_id()] = [a.get_instance_id(), b.get_instance_id(), a.position, b.position]

## cam92: `ms`, the meshes it will hide for a body, and what goes with them
static func join(ms: Array) -> void:
	for m in ms.duplicate(): for p in _company(m): if not ms.has(p): ms.append(p)

static func _company(m: Node) -> Array:
	var out: Array = []
	for n in _nodes(_with.get(m.get_instance_id(), [])): for p in _drawn(n): if not out.has(p): out.append(p)
	return out

## (a level that has been freed)
static func _tidy() -> void:
	for d: Dictionary in [_doors, _with, _pairs, _gone]:
		for k in d.keys(): if not is_instance_id_valid(k): d.erase(k)

static func _drawn(n: Node) -> Array:
	var out := n.find_children("*", "GeometryInstance3D", true, false)
	if n is GeometryInstance3D: out.append(n)
	return out.filter(func(m): return not m is Label3D and m.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)     # (a hidden prop keeps its shadow, as before)

## lens_hide.hide(m): what goes with it (nothing for most meshes)
static func take(m: Node) -> Array:
	var id := m.get_instance_id()
	if not _doors.has(id) and not _with.has(id) and not _pairs.has(id): return []
	var ids: Array = _company(m).map(func(p): return p.get_instance_id())
	var d: Dictionary = _doors.get(id, {})
	var n := instance_from_id(d.node) as Node3D if d else null
	if n:
		for p in _drawn(n): if p != m: ids.append(p.get_instance_id())
		if absf(n.position.y - d.y) < 0.3: ids.append_array(d.frame)
	var pr: Array = _pairs.get(id, [])
	var two := _nodes(pr.slice(0, 2))
	if two.size() == 2 and two[0].position.distance_to(pr[2]) < 0.1 and two[1].position.distance_to(pr[3]) < 0.1:
		var own: Node = two[0] if two[0] == m or two[0].is_ancestor_of(m) else two[1]
		for p in _drawn(two[1] if own == two[0] else two[0]): ids.append(p.get_instance_id())
	if not _gone.has(id): _gone[id] = []
	_gone[id].append(ids)
	return _nodes(ids)

## lens_hide.show(m): what comes back with it
static func give(m: Node) -> Array:
	var g: Array = _gone.get(m.get_instance_id(), [])
	return [] if g.is_empty() else _nodes(g.pop_back())

static func _nodes(ids: Array) -> Array:
	return ids.filter(func(i): return is_instance_id_valid(i)).map(func(i): return instance_from_id(i))
