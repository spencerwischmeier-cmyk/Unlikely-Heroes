extends Node
## walk156 (`--no-walk156` = off; `--walk156-log` prints what it did): the rest of the props that look standable now are.
## Spencer, PC playtest: "there's a lot of assets that it looks like you can jump onto, but you just fall right through them."
## walk154 fixed the crate piles outside the Freight Depot and left the rest; this finishes it. Colliders only, nothing is moved or added to the picture.
##  - DEPOT   the crate piles inside the Depot (bays 1-3, clutter151 already removed the clutter) get walk154's stepped bodies
##            (walk154's own stacking code, run on the piles it skipped).
##  - TOPS    for a short list of props (sky-berth freighter deck, jib-crane decks, dock crane, sky-berth and yard-rim containers,
##            tea-house tiers, spice-stall counters, fuel tanks) every flat upward-facing patch with no floor under it gets a box
##            made from the mesh's own faces (patches at the same spot within 0.45 m merge). A patch low over the ground or
##            over another solid (<= 1.3 m) is a solid block down to it; a higher one is a 0.3 m slab (so you can pass under a deck).
##            Containers are solid blocks to the ground. Patches already solid under half their sample points are left.
##            Cloth awnings and anything not in the list stay non-solid. Bodies live in world space; a prop that has moved
##            after 3 s (a crane or the freighter bobbing) loses its bodies.
## Cost: a few dozen boxes, built once, one frame after the late files.

const Walk154 := preload("res://scripts/level/walk154/walk154.gd")
const M319 := preload("res://scripts/level/mem319/mem319.gd")
const L497 := preload("res://scripts/level/load497/load497.gd")   # load497: the triangle reading runs on worker threads
const Device := preload("res://scripts/device.gd")
const DEPOT := Rect2(56.0, 8.0, 86.0, 50.0)
const KEYS := ["D_freighter", "D_jib_crane", "jib_crane", "dock_crane", "fuel_tanks", "spice_stall", "tea_house", "container"]
const BERTH := Rect2(120.0, 20.0, 60.0, 30.0)

static func a(f: String) -> bool: return OS.get_cmdline_user_args().has(f)
static func on() -> bool: return not a("--no-walk156")

## i976 (`--no-i976`, PC): the dock crane stands at 45 degrees, but its blocks were lined up with the world: their corners hung up to 0.7 m
## out in the air at head height and stopped Vesk short of what stands behind it. Its patches are now read, and its blocks placed, along
## its own sides. (The other turned props are left: the jib cranes' decks are round, the tea house is 14 degrees off and on a jump route.)
static var i976 := not Device.phone() and not a("--no-i976")
const TURNED := ["dock_crane"]
const FRAME_GAP := 0.35      # m between the beams of one frame: read along its sides they no longer touch at the corners

static func turn(m: Node3D, path: String) -> Basis:
	if not i976 or not TURNED.any(func(k): return path.contains(k)): return Basis()
	var x := m.global_transform.basis.x
	return Basis(Vector3.UP, fposmod(atan2(-x.z, x.x), PI * 0.5))       # (a quarter turn looks the same)

var tops: Array = []       # [{p, name}] a world point on every body top (for the test)
var depot_fixed := 0
var boxes := 0
var done := false
var _old: Array = []
var _work: L497
var _made: Array = []      # [{node, at, body}]

func _ready() -> void:
	if not on(): return
	_apply.call_deferred()

func _exit_tree() -> void:
	if _work != null: _work.finish()
	preload("res://scripts/level/fix496/fix496.gd").free_held(_old)   # fix496: a reload inside the 3 s hold

func _apply() -> void:
	var L = Game.level
	if L == null: return
	for i in 4:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var t0 := Time.get_ticks_usec()
	var w: Node = Walk154.new()
	for n in L.find_children("crates*", "Node3D", true, false):
		var root := n as Node3D
		if root is CollisionObject3D or root is MeshInstance3D: continue
		var holder := root.get_parent() as Node3D
		if holder == null or holder == L: continue
		var gp := root.global_position
		if not DEPOT.has_point(Vector2(gp.x, gp.z)): continue
		if w._skip(root, holder, L): continue
		var before: int = w._made.size()
		w._stack(root, holder)
		if w._made.size() > before: _made.append({node = holder, at = holder.global_position, body = w._made.back().body, holder = holder})
	depot_fixed = w.fixed
	tops.append_array(w.tops)
	w.tops.clear()
	_old = w._old.duplicate()
	w._old.clear()   # fix496: soak495 frees a walk154's held boxes as it goes; these are ours now
	w.free()
	var sp := L.get_world_3d().direct_space_state
	var t3 := get_tree().create_timer(3.0)
	var todo: Array = []       # load497: the props whose triangles the workers read
	if L497.ON: _work = L497.new()
	for node in L.find_children("*", "MeshInstance3D", true, false):
		var m := node as MeshInstance3D
		if m.mesh == null or m.skin != null or not m.is_visible_in_tree(): continue
		var pth := String(L.get_path_to(m))
		var tn := pth.get_slice("/", 0)
		if tn.begins_with("WorldBeyond") or tn.begins_with("SkyWorld"): continue
		var key := ""
		for k in KEYS: if pth.contains(k): key = k; break
		if key == "": continue
		var c := m.global_position
		if key == "container":
			var ok := BERTH.has_point(Vector2(c.x, c.z)) or (c.z < -150.0 and tn == "Spread_yard")
			if not ok: continue
		if L497.ON:
			var tb := turn(m, pth)
			_work.add(m.mesh, Transform3D(tb.inverse()) * m.global_transform)
			todo.append([m, m.global_position, pth, key == "container", tb]); continue
		_tops(L, sp, m, key == "container")
	if L497.ON:
		if not await _work.run(self): return
		for i in todo.size(): _place(L, sp, _work.out[i], todo[i][0], todo[i][1], todo[i][2], todo[i][3], todo[i][4])
		_work = null
	if L497.DUMP: _dump()
	# (the 3 s count from the frame everything was read in, workers or not: water351 looks for clear floor at about that time)
	if t3.time_left > 0.0 and not await preload("res://scripts/level/flake265/flake265.gd").wait(self, t3.time_left): return
	for e in _made.duplicate():
		if is_instance_valid(e.node) and preload("res://scripts/level/reload410/reload410.gd").walk_moved((e.node as Node3D).global_position, e.at, e.has("holder")) and is_instance_valid(e.body):   # reload410: a bob is not a move
			(e.body as Node).queue_free()
			if a("--walk156-log"): print("[walk156] moved ", e.node.get_path(), " ", e.at, " -> ", e.node.global_position)
			if e.has("holder"):
				depot_fixed -= 1
				for o in _old: if o.holder == e.node: e.node.add_child(o.body); o.body = null
			else: boxes -= 1
			tops = tops.filter(func(t): return t.holder != e.node)
	for o in _old: if o.body != null and is_instance_valid(o.body) and o.body.get_parent() == null: o.body.queue_free()
	if a("--walk156-log"): print("[walk156] depot piles %d, %d top boxes, %.1f ms" % [depot_fixed, boxes, (Time.get_ticks_usec() - t0) / 1000.0])
	if L497.DUMP: print("[walk156-dump] FINAL"); _made = _made.filter(func(e): return is_instance_valid(e.body) and not (e.body as Node).is_queued_for_deletion()); _dump()
	done = true

func _tops(L: Node, sp: PhysicsDirectSpaceState3D, m: MeshInstance3D, block: bool) -> void:
	var f: PackedVector3Array = M319.faces(m.mesh) if M319.ON else m.mesh.get_faces()   # mem319: get_faces() kept a TriangleMesh in the mesh
	if f.size() < 3 or f.size() > 60000: return
	var pth := String(L.get_path_to(m)); var b := turn(m, pth)
	_place(L, sp, _merge(L497.patches(f, Transform3D(b.inverse()) * m.global_transform)), m, m.global_position, pth, block, b)

func _merge(rs: Array, gap := 0.0) -> Array:
	# merge patches at one spot within 0.45 m of each other in height (ribbed roofs)
	var merged := true
	while merged:
		merged = false
		for i in rs.size():
			for j in range(i + 1, rs.size()):
				var p: Dictionary = rs[i]; var q: Dictionary = rs[j]
				if absf(p.y - q.y) < 0.45 and p.lo.x <= q.hi.x + gap and p.hi.x + gap >= q.lo.x and p.lo.z <= q.hi.z + gap and p.hi.z + gap >= q.lo.z:
					p.y = (p.y * p.a + q.y * q.a) / (p.a + q.a); p.a += q.a
					p.lo = p.lo.min(q.lo); p.hi = p.hi.max(q.hi)
					rs.remove_at(j); merged = true; break
			if merged: break
	return rs

## the ray checks and the bodies (`m` may be gone by now; its place and path are from when its triangles were read)
func _place(L: Node, sp: PhysicsDirectSpaceState3D, rs: Array, m, at: Vector3, path: String, block: bool, b := Basis()) -> void:
	if b != Basis(): rs = _merge(rs, FRAME_GAP)
	for r in rs:
		var sx: float = r.hi.x - r.lo.x - 0.1
		var sz: float = r.hi.z - r.lo.z - 0.1
		if r.a < 0.6 or sx < 0.6 or sz < 0.6: continue
		var top: float = r.y
		if top > 8.0 and not block: continue
		var ctr := b * Vector3((r.lo.x + r.hi.x) * 0.5, top, (r.lo.z + r.hi.z) * 0.5)
		var solid := 0; var tot := 0
		for dx in [-0.3, 0.0, 0.3]:
			for dz in [-0.3, 0.0, 0.3]:
				var pt := ctr + b * Vector3(dx * sx, 0.0, dz * sz)
				var q := PhysicsRayQueryParameters3D.create(pt + Vector3.UP * 0.6, pt + Vector3.DOWN * 0.3); q.collision_mask = 1
				tot += 1
				if not sp.intersect_ray(q).is_empty(): solid += 1
		if solid * 2 >= tot: continue
		var dq := PhysicsRayQueryParameters3D.create(ctr + Vector3.DOWN * 0.1, ctr + Vector3.DOWN * 60.0); dq.collision_mask = 1
		var dh := sp.intersect_ray(dq)
		var elev: float = 99.0 if dh.is_empty() else top - (dh.position as Vector3).y
		var h := 0.3
		if block or elev <= 1.3: h = clampf(elev, 0.3, 8.0) if not dh.is_empty() else 0.3
		if block and dh.is_empty(): h = 0.3
		var sb := StaticBody3D.new(); sb.name = "Walk156Body"
		var cs := CollisionShape3D.new(); var sh := BoxShape3D.new()
		sh.size = Vector3(sx, h, sz); cs.shape = sh; sb.add_child(cs)
		L.add_child(sb); sb.global_transform = Transform3D(b, Vector3(ctr.x, top - h * 0.5, ctr.z))
		boxes += 1
		_made.append({node = m, at = at, body = sb})
		tops.append({p = ctr, name = path, holder = m})
		if a("--walk156-log"): print("[walk156] ", path.right(40), " top ", snappedf(top, 0.01), " ", Vector2(sx, sz).snapped(Vector2(.1, .1)), " h ", snappedf(h, 0.1), " elev ", snappedf(elev, 0.1), " at ", ctr.snapped(Vector3.ONE * 0.1), " turned ", snappedf(rad_to_deg(b.get_euler().y), 1.0))

## load497: every body, exact, for the on/off comparison
func _dump() -> void:
	for e in _made:
		for cs in (e.body as Node).get_children(): print("[walk156-dump] ", var_to_str((cs as Node3D).global_transform.origin), " ", var_to_str(((cs as CollisionShape3D).shape as BoxShape3D).size))
	for t in tops: print("[walk156-dump] top ", var_to_str(t.p))
