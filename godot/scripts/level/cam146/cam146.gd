extends Node
## cam146 (`--no-cam146` = off; `--cam146-log` prints what it hides): the fight camera never shows the inside of a prop.
## Beta passes 26-27: in the docks fight the lens ended up against / inside a container and a bollard (one frame of solid yellow,
## then half a second of grey-teal haze), and in the Crane Bot arena a stack or crate filled half the picture. The boom
## (camera_rig.gd, cam92, cam98) already keeps the lens out of solids as far as the walls allow, and cam92 hides SMALL props; this
## adds what was left, as one more small director beside fix142 (same late-file pattern, no second camera):
##  - BLOCKS   at build (a late area, after the spread) every static body in the fight areas (zone rects with waves, the boss
##             arena, the docks piers and the container canyon) that is a hideable size (top above 0.6 m, 1 m to 14 m high, at most 8 m wide) gets its picture recorded: the meshes that draw it (its own, its model holder's, or the pieces
##             next to it). The static batcher would merge those into 64 m cell batches, where one piece cannot be taken out;
##             they get a note (meta `cam146`) so the batcher leaves them as they are (PC only; the phone build is not touched).
##  - LENS     every frame a ball at the lens and five short rays through the picture (centre and corners, ~1 m) are cast; a
##             recorded block they touch is taken off the render layers AT ONCE (no dither, no fade) and stays off for at least
##             0.45 s after the view is clear, and until the lens is more than 1.3 m from its box (no pop at the lens).
##  - SIGHT    20 times a second the lines lens-to-Vesk (chest and head) are cast; a recorded block in the way (never what he
##             stands on, never the floor) goes after ~0.1 s the same way, so a crate or timber stack never covers him.
## Meshes are hidden through lens_hide.gd (counted, so fix142 and this can hide the same piece). At most 8 at once; colliders are
## untouched. Cost: one ball query a frame, a handful of rays only when something is within ~1.3 m of the lens; nothing allocated per frame.

const D506 := preload("res://scripts/level/draw506/draw506.gd")   # its put() moves an instance and its shadow
const Device := preload("res://scripts/device.gd")
const LH := preload("res://scripts/level/cam146/lens_hide.gd")
const L272 := preload("res://scripts/level/look272/look272.gd")
const MAX_HID := 8
const HOLD := 0.45
const L495 := preload("res://scripts/level/load495/load495.gd")
const NEAR := 1.3

static func a(f: String) -> bool: return OS.get_cmdline_user_args().has(f)
static func on() -> bool: return not a("--no-cam146") and not Device.phone()

var log_on := a("--cam146-log")
var blocks: Dictionary = {}        # body RID -> { ms: Array[VisualInstance3D], n: Node }
var hid: Dictionary = {}           # body RID -> { ms, hold, dw, stamp }
var stats := {blocks = 0, marked = 0, hides = 0, lens_hides = 0, sight_hides = 0}
var _ball := SphereShape3D.new()
var _big := SphereShape3D.new()
var _sq := PhysicsShapeQueryParameters3D.new()
var _bq := PhysicsShapeQueryParameters3D.new()
var _rq := PhysicsRayQueryParameters3D.new()
var _ex: Array[RID] = []
var _t := 0.0
var _chk := 0
var _seen: Dictionary = {}
var _mk: Array = []                # nodes to keep out of the batcher if the body in hand becomes a block
var _tried: Dictionary = {}        # body RIDs already looked at (a late body, e.g. the boss kit's posts, is recorded the first time the view touches it)
var _pl: Node3D

func _ready() -> void:
	if not on(): set_process(false); return
	process_priority = 132          # after cam92 / fix142 / crowd123
	_ball.radius = 0.45; _big.radius = NEAR
	_sq.shape = _ball; _sq.collision_mask = 1
	_bq.shape = _big; _bq.collision_mask = 1
	_rq.collision_mask = 1
	_register.call_deferred()

# ---------------------------------------------------------------- the blocks
func _regions() -> Array:
	var out: Array = []
	var L = Game.level
	if L == null: return out
	if L.get("zones") != null:
		for z in L.zones:
			if z.has("waves") or str(z.get("kind", "")) == "boss": out.append((z.rect as Rect2).grow(6.0))
	if L.get("islands") != null:
		for k in ["pier_a", "pier_b", "pier_c", "arena"]:
			if L.islands.has(k): out.append((L.islands[k] as Rect2).grow(6.0))
		# the container canyon (Pier D) is not an island of its own: x 56..84, z 10..50 before the docks shift (+30)
		if L.islands.has("pier_a"): out.append(Rect2((L.islands.pier_a as Rect2).end.x + 4.0, 10.0, 36.0, 40.0))
	return out

func _in_regions(p: Vector3, regs: Array) -> bool:
	for r in regs: if (r as Rect2).has_point(Vector2(p.x, p.z)): return true
	return false

func _register() -> void:
	var L = Game.level
	if L == null: return
	var regs := _regions()
	var t0 := Time.get_ticks_usec()
	var mmi_all: Array = []
	for m in L.find_children("*", "MultiMeshInstance3D", true, false):
		var mm := m as MultiMeshInstance3D
		if mm.multimesh == null or mm.multimesh.mesh == null or mm.multimesh.instance_count > 600 or String(mm.name).begins_with("Chaos_"): continue
		if not _in_regions(mm.global_position, regs) and mm.multimesh.get_aabb().size.length() > 200.0: continue
		for i in mm.multimesh.visible_instance_count if mm.multimesh.visible_instance_count >= 0 else mm.multimesh.instance_count:
			var xf := mm.multimesh.get_instance_transform(i)
			var wp := mm.global_transform * xf.origin
			if _in_regions(wp, regs): mmi_all.append([mm, i, xf, wp])
	for n in L.find_children("*", "CollisionObject3D", true, false):
		if not (n is StaticBody3D or n is AnimatableBody3D): continue
		var b := n as CollisionObject3D
		if not _in_regions(b.global_position, regs): continue
		_try_one(b, mmi_all)
	L495.near_done()
	if log_on: print("[cam146] %d blocks recorded, %d pieces kept out of the batcher, %.1f ms" % [stats.blocks, stats.marked, (Time.get_ticks_usec() - t0) / 1000.0])

## one body: record it as a block when it is a hideable size and its picture can be found (false: not a block)
func _try_one(b: CollisionObject3D, mmi_all: Array) -> bool:
	_tried[b.get_rid()] = true
	if b.collision_layer & 1 == 0: return false
	# cam149: a crate in "targets" is still a prop (the arena's magnet crates and cover crates); only real targets (bots, the boss) are not
	if b.is_in_group("boss") or (b.is_in_group("targets") and not b.is_in_group("crate")): return false
	if _path_has(b, "sign") or _path_has(b, "label") or _path_has(b, "poster"): return false
	var gp := b.global_position
	_mk.clear()
	var ms := _meshes_for(b)
	var inst: Array = []
	if ms.is_empty():
		# a piece drawn by a multimesh (a scatter pass): the instances standing on its body
		for it in L495.near(mmi_all, gp) if L495.ON else mmi_all:     # load495: only the pieces in the cells around the body, in the same order
			var wp: Vector3 = it[3]
			if Vector2(wp.x - gp.x, wp.z - gp.z).length() < 0.9 and absf(wp.y - gp.y) < 3.0 and inst.size() < 4: inst.append(it)
		if inst.is_empty(): return false
	var box := _box(ms, inst)
	if box.end.y < 0.6 or box.size.y < 1.0: return false                         # floors, thin plates, kerbs (the lens is above them)
	if box.size.y > 14.0 or maxf(box.size.x, box.size.z) > 8.0: return false      # towers, buildings, frames
	for n in _mk:
		if not n.has_meta(&"cam146"):
			n.set_meta(&"cam146", true)
			stats.marked += 1
	blocks[b.get_rid()] = { ms = ms, inst = inst, n = b }
	stats.blocks += 1
	return true

static func _path_has(n: Node, w: String) -> bool:
	var p: Node = n
	for i in 3:
		if p == null: break
		if String(p.name).to_lower().contains(w): return true
		p = p.get_parent()
	return false

## the meshes that draw a body: the mesh it hangs under (and its model), the group it sits in (a small one), or the pieces next to it
func _meshes_for(b: CollisionObject3D) -> Array:
	var ms: Array = []
	var p := b.get_parent()
	if p == null: return ms
	var L = Game.level
	# cam149: a body that carries its own picture (the magnet crates' model, a whack prop) is drawn by its own children, not its neighbours
	_collect(b, ms, 0)
	if not ms.is_empty():
		_mark(b)
		for m in ms: _mark(m)
		return ms
	if p is MeshInstance3D:
		_collect(p, ms, 0)
		_mark(p)
	elif p is Node3D and p != L and p.get_child_count() <= 8 and not String(p.name).begins_with("Spread_"):
		_collect(p, ms, 0)
		if not ms.is_empty(): _mark(p)
	else:
		var c := b.global_position
		for ch in p.get_children():
			if ch is MeshInstance3D and (ch as MeshInstance3D).mesh != null and not (ch as Node3D).get_child_count() > 6:
				var g := ch as MeshInstance3D
				var bx: AABB = g.global_transform * g.get_aabb()
				if bx.get_center().distance_to(c) < 3.5 and bx.size.length() < 9.0:
					ms.append(g); _mark(g)
	return ms

func _collect(n: Node, out: Array, depth: int) -> void:
	if out.size() >= 24: return
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null: out.append(n)
	if depth < 4:
		for ch in n.get_children():
			if not (ch is CollisionObject3D) and not (ch is Light3D): _collect(ch, out, depth + 1)

func _mark(n: Node) -> void:
	_mk.append(n)

func _box(ms: Array, inst: Array = []) -> AABB:
	var box := AABB(); var first := true
	for m in ms:
		if not is_instance_valid(m): continue   # (casting a freed object errors, so test first)
		var g := m as MeshInstance3D
		var bx: AABB = g.global_transform * g.get_aabb()
		box = bx if first else box.merge(bx); first = false
	for it in inst:
		if not is_instance_valid(it[0]): continue
		var mm := it[0] as MultiMeshInstance3D
		var bx: AABB = (mm.global_transform * (it[2] as Transform3D)) * mm.multimesh.mesh.get_aabb()
		box = bx if first else box.merge(bx); first = false
	return box

# ---------------------------------------------------------------- every frame
func _lens() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return Vector3.INF
	if cam.get_parent() is SpringArm3D:
		var arm := cam.get_parent() as SpringArm3D
		return arm.global_transform * Vector3(0, 0, arm.spring_length)
	return cam.global_position

func _process(dt: float) -> void:
	if _pl == null:
		_pl = Game.player
		if _pl == null: return
	var cam := get_viewport().get_camera_3d()
	if cam == null or blocks.is_empty(): return
	var lens := _lens()
	if lens == Vector3.INF: return
	var space := cam.get_world_3d().direct_space_state
	_seen.clear()
	_ex.clear(); _ex.append(_pl.get_rid())
	# a ball round the lens first: nothing within ~1.3 m means nothing to do this frame
	_bq.transform = Transform3D(Basis(), lens); _bq.exclude = _ex
	var near := space.intersect_shape(_bq, 6)
	if not near.is_empty():
		_sq.transform = Transform3D(Basis(), lens); _sq.exclude = _ex
		for h in space.intersect_shape(_sq, 6): _touch(h.rid, true, h.collider)
		var vs := get_viewport().get_visible_rect().size
		for k in 5:
			var sp := Vector2(0.5, 0.5)
			match k:
				1: sp = Vector2(0.1, 0.12)
				2: sp = Vector2(0.9, 0.12)
				3: sp = Vector2(0.1, 0.88)
				4: sp = Vector2(0.9, 0.88)
			var dir := cam.project_ray_normal(sp * vs)
			_cast(space, lens, lens + dir * 1.05, true)
	# the sight lines to Vesk, 20 times a second
	_t -= dt
	if _t <= 0.0:
		_t = 0.05
		_chk += 1
		var pp := _pl.global_position
		for hy in [1.0, 1.7]:
			_cast(space, lens, pp + Vector3(0, hy, 0), false)
		# cam149: and the line to the boss while he is up and near: crates / stacks (low props only) between camera and boss go too
		var bs := _boss_node()
		if bs != null:
			var bc: Vector3 = bs.call("center")
			if bc.distance_to(lens) < 45.0: _cast(space, lens, bc, false, true)
	_release(dt, lens)

var _bn: Node3D = null
func _boss_node() -> Node3D:
	if is_instance_valid(_bn) and not bool(_bn.get("dead")) and _bn.is_in_group("boss"): return _bn
	_bn = null
	for n in get_tree().get_nodes_in_group("boss"):
		if n is Node3D and n.has_method("center") and not bool(n.get("dead")) and (n as Node3D).is_visible_in_tree():
			_bn = n; break
	return _bn

func _cast(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3, at_once: bool, low := false) -> void:
	if from.distance_squared_to(to) < 0.04: return
	_ex.clear(); _ex.append(_pl.get_rid())
	_rq.from = from; _rq.to = to
	for i in 3:
		_rq.exclude = _ex
		var h := space.intersect_ray(_rq)
		if h.is_empty(): return
		var rid: RID = h.rid
		_ex.append(rid)
		_touch(rid, at_once, h.collider, low)

func _touch(rid: RID, at_once: bool, node: Object = null, low := false) -> void:
	if not blocks.has(rid):
		if _tried.has(rid) or not (node is StaticBody3D or node is AnimatableBody3D) or not _try_one(node as CollisionObject3D, []): return
	_seen[rid] = true
	if hid.has(rid):
		hid[rid].hold = HOLD
		if node is AnimatableBody3D: hid[rid].box = _box(hid[rid].ms, hid[rid].inst)      # a crate the magnet drags: its box moves
		return
	var e: Dictionary = blocks[rid]
	if hid.size() >= MAX_HID: return
	# what Vesk stands on stays; the floor stays
	var box := _box(e.ms, e.inst)
	var pp := _pl.global_position
	if pp.y >= box.end.y - 0.35 and box.grow(0.25).has_point(Vector3(pp.x, box.position.y + 0.1, pp.z)): return
	if box.end.y < 0.6 or box.size.y < 1.0: return
	if low and box.size.y > 3.2: return          # the boss line only takes crates and stacks, never the arena's frames and posts
	if not at_once:
		# the sight line must stay blocked for ~0.1 s (two checks) before the block goes
		var d: Dictionary = e
		d.dw = (float(d.get("dw", 0.0)) + 0.05) if int(d.get("stamp", -9)) >= _chk - 2 else 0.05
		d.stamp = _chk
		if float(d.dw) < 0.1: return
	for m in e.ms:
		if is_instance_valid(m): LH.hide(m)
	for it in e.inst: _mm_set(it, true)
	var l64: Array = preload("res://scripts/level/cam497/cam497.gd").with(box, L272.pieces_for(box))      # cam497: the other kits' too; look272: the look64 dressing on it goes with it
	L272.set_hidden(l64, true)
	hid[rid] = { ms = e.ms, inst = e.inst, hold = HOLD, box = box, l64 = l64 }
	stats.hides += 1
	if at_once: stats.lens_hides += 1
	else: stats.sight_hides += 1
	if log_on: print("[cam146] hides ", (e.n as Node).get_path(), " ", "lens" if at_once else "sight", " ", box.size.snapped(Vector3(0.1, 0.1, 0.1)))

func _release(dt: float, lens: Vector3) -> void:
	if hid.is_empty(): return
	var drop: Array = []
	for rid in hid:
		var e: Dictionary = hid[rid]
		if _seen.has(rid): continue
		# not let back while the lens is still close to it (no pop at the lens)
		if (e.box as AABB).grow(NEAR).has_point(lens):
			e.hold = maxf(e.hold, 0.1)
			continue
		e.hold -= dt
		if e.hold <= 0.0: drop.append(rid)
	for rid in drop:
		for m in hid[rid].ms: if is_instance_valid(m): LH.show(m)
		for it in hid[rid].inst: _mm_set(it, false)
		L272.set_hidden(hid[rid].get("l64", []), false)
		hid.erase(rid)

## one instance of a multimesh: scaled to nothing (hidden) or put back
func _mm_set(it: Array, off: bool) -> void:
	if not is_instance_valid(it[0]): return
	var mm := it[0] as MultiMeshInstance3D
	if mm.multimesh == null or int(it[1]) >= mm.multimesh.instance_count: return
	var xf: Transform3D = it[2]
	D506.put(mm.multimesh, int(it[1]), Transform3D(Basis.from_scale(Vector3(0.0001, 0.0001, 0.0001)), xf.origin) if off else xf)
