extends Node
## walk154 (`--no-walk154` = off; `--walk154-log` prints what it fixed): props that LOOK like something to stand on now are.
## Spencer, PC playtest: "there's a lot of assets that it looks like you can jump onto, but you just fall right through them."
## The audit (walk154_audit.gd, `--walk154-audit=<file>`, run with --no-batch) listed the glb crate piles of the plaza, terrace, junkyard, crane yard and the docks outside the Freight Depot:
## stepped piles (0.4 / 0.8 / 1.1 m crates) that read as steps but had a full-height box or none.
## One director, one frame after the late files have built:
##  - STACKS  every Node3D named "crates*" that holds a glb mesh, is not under a moving body and is not inside the Freight
##            Depot (bays 1-3, clutter151's) gets ONE static body in its holder's frame. Most already had a plain full-height box
##            (flat top 0.3 m above the steps: Vesk stood in the air over the lower crates, and the wider lower steps were not solid);
##            that box is replaced, and one pile had no body at all. The crate
##            piles are stepped, so the body is built from the pile's own upward faces: one box per flat top level (0.1 m
##            bands, at least 0.3 m2), standing from the pile's floor to that top. A stepped pile gets a stepped body.
##  - NOTE    a prop's top is the only thing used, never its sides: boxes are shrunk 0.05 m so a rim does not snag.
## Colliders only: nothing is hidden, moved or added to the picture. Cost: a few dozen boxes, built once.

const Device := preload("res://scripts/device.gd")
const S495 := preload("res://scripts/level/stuck495/stuck495.gd")   # stuck495
const M319 := preload("res://scripts/level/mem319/mem319.gd")
const L497 := preload("res://scripts/level/load497/load497.gd")
const DEPOT := Rect2(56.0, 8.0, 86.0, 50.0)     # Freight Depot (bays 1-3): clutter151's, only listed
const MIN_AREA := 0.3

static func a(f: String) -> bool: return OS.get_cmdline_user_args().has(f)
static func on() -> bool: return not a("--no-walk154")

var tops: Array = []          # world points on the top of every fixed level: [{p, name}]
var fixed := 0
var skipped_depot: Array = []
var _made: Array = []
var done := false
const Soak495 := preload("res://scripts/level/soak495/soak495.gd")
var _old: Array = []

func _ready() -> void:
	if not on(): return
	_apply.call_deferred()

func _apply() -> void:
	var L = Game.level
	if L == null: return
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var t0 := Time.get_ticks_usec()
	for n in L.find_children("crates*", "Node3D", true, false):
		var root := n as Node3D
		if root is CollisionObject3D or root is MeshInstance3D: continue
		var holder := root.get_parent() as Node3D
		if holder == null or holder == L: continue
		if _skip(root, holder, L):
			if a("--walk154-log"): print("[walk154] skip ", root.get_path(), " ", root.global_position.snapped(Vector3(.1,.1,.1)), " chain ", _chain(root))
			continue
		var gp := root.global_position
		if DEPOT.has_point(Vector2(gp.x, gp.z)):
			skipped_depot.append(gp); continue
		_stack(root, holder)
	_tri.clear()
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 3.0): return   # a pile that rides a crane hook or a belt moves: its body goes
	for e in _made.duplicate():
		if is_instance_valid(e.holder) and (e.holder as Node3D).global_position.distance_to(e.at) > 0.05:
			for o in _old: if o.holder == e.holder: e.holder.add_child(o.body); S495.give_back(e.body, o.body)
			if is_instance_valid(e.body): (e.body as Node).queue_free()
			tops = tops.filter(func(t): return t.holder != e.holder)
			fixed -= 1
	if a("--walk154-log"): print("[walk154] %d crate piles got bodies (%d tops), %d left in the Depot, %.1f ms" % [fixed, tops.size(), skipped_depot.size(), (Time.get_ticks_usec() - t0) / 1000.0])
	for o in _old: if is_instance_valid(o.body) and o.body.get_parent() == null: o.body.queue_free()
	done = true

## soak495: the plain boxes taken off the piles wait out of the tree until the last check (3 s); a Quit to Title before
## that left them behind for the rest of the session (about 25 bodies a quit)
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and Soak495.ON:
		for o in _old: if is_instance_valid(o.body) and (o.body as Node).get_parent() == null: (o.body as Node).free()

func _skip(root: Node3D, holder: Node3D, L: Node) -> bool:
	var p: Node = root
	while p != null and p != L:
		if p is CollisionObject3D: return true
		var tn := String(p.name)
		if p.get_parent() == L and (tn.begins_with("WorldBeyond") or tn.begins_with("SkyWorld") or tn.begins_with("StaticBatches")): return true
		p = p.get_parent()
	return false

func _stack(root: Node3D, holder: Node3D) -> void:
	var inv := holder.global_transform.affine_inverse()
	var g := {}
	var ymin := INF
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null: continue
		var f: PackedVector3Array = _faces_of(m.mesh)
		if f.size() < 3 or f.size() > 60000: continue
		var xf := inv * m.global_transform
		for i in range(0, f.size(), 3):
			var p0 := xf * f[i]; var p1 := xf * f[i + 1]; var p2 := xf * f[i + 2]
			ymin = minf(ymin, minf(p0.y, minf(p1.y, p2.y)))
			var nr := (p1 - p0).cross(p2 - p0)
			var ar := nr.length() * 0.5
			if ar < 0.0001 or nr.normalized().y < 0.95: continue
			var key := int(round(((p0.y + p1.y + p2.y) / 3.0) * 10.0))
			if not g.has(key): g[key] = {y = 0.0, a = 0.0, lo = Vector3.INF, hi = -Vector3.INF}
			var e: Dictionary = g[key]
			e.y += (p0.y + p1.y + p2.y) / 3.0 * ar; e.a += ar
			e.lo = e.lo.min(p0.min(p1).min(p2)); e.hi = e.hi.max(p0.max(p1).max(p2))
	if g.is_empty() or ymin == INF: return
	var sb := StaticBody3D.new(); sb.name = "Walk154Body"
	var n := 0
	for k in g:
		var e: Dictionary = g[k]
		if e.a < MIN_AREA: continue
		var top: float = e.y / e.a
		var h := top - ymin
		if h < 0.15: continue
		var sx: float = (e.hi.x - e.lo.x) - 0.1
		var sz: float = (e.hi.z - e.lo.z) - 0.1
		if sx < 0.4 or sz < 0.4: continue
		var cs := CollisionShape3D.new(); var sh := BoxShape3D.new()
		sh.size = Vector3(sx, h, sz); cs.shape = sh
		cs.position = Vector3((e.lo.x + e.hi.x) * 0.5, ymin + h * 0.5, (e.lo.z + e.hi.z) * 0.5)
		sb.add_child(cs); n += 1
		for k2 in [Vector3(cs.position.x, top, cs.position.z), Vector3(cs.position.x - sx * 0.2, top, cs.position.z - sz * 0.2), Vector3(cs.position.x + sx * 0.2, top, cs.position.z + sz * 0.2)]:
			tops.append({p = holder.global_transform * k2, name = String(root.get_path()), holder = holder})
	if n == 0: sb.free(); return
	for c in holder.get_children():       # the plain full-height box place() gave it (a flat top above the steps): the stepped body replaces it
		if c is StaticBody3D and c.get_child_count() == 1 and (c.get_child(0) as CollisionShape3D).shape is BoxShape3D:
			_old.append({holder = holder, body = c}); S495.swapped(c, sb); holder.remove_child(c)   # stuck495: cam254 hands the pile's drawing to the new body
	holder.add_child(sb)
	_made.append({holder = holder, at = holder.global_position, body = sb})
	fixed += 1
	if a("--walk154-log"): print("[walk154] pile ", root.global_position.snapped(Vector3(.1, .1, .1)), " ", n, " levels, old box ", _old.size())

## load497: the piles share a few crate meshes; each one's triangles are read once a pass (cleared when the pass ends)
var _tri := {}
func _faces_of(mesh: Mesh) -> PackedVector3Array:
	if _tri.has(mesh): return _tri[mesh]
	var f: PackedVector3Array = M319.faces(mesh) if M319.ON else mesh.get_faces()   # mem319: get_faces() kept a TriangleMesh in the mesh
	if L497.ON: _tri[mesh] = f
	return f

func _chain(n: Node) -> String:
	var s := ""
	var p: Node = n.get_parent()
	for i in 4:
		if p == null: break
		s += "<" + p.get_class() + ":" + String(p.name).left(14) + ":" + str(p.get_children().filter(func(c): return c is CollisionObject3D).size()) + " "
		p = p.get_parent()
	return s
