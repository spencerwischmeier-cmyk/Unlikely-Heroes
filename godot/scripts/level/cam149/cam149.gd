extends Node
## cam149 (`--no-cam149` = off; `--cam149-log` prints what it hides): the lens is never inside a see-through steel frame.
## Beta pass 28: in the docks fight one frame (340-342) was filled by a blue lattice (the dock crane's leg, `D_dock_crane`, 6 x 13 x 6 m).
## cam146 finds what hides through PHYSICS (balls and rays at the lens against static bodies, 8 m wide at most), so a piece with no
## collider - the lattice cranes, the trusses under the piers, gantry frames - is invisible to it however small or big its box is.
## This adds the same idea for those pieces, using their real triangles instead of the box (a lattice is mostly air, so the box would
## hide a whole crane whenever the lens is merely near it):
##  - PIECES   at build (PC only, one frame after the spread; each gets a note so the static batcher keeps it apart) every mesh in the fight areas that has no collider and no body near it, is not a
##             character or a thin pole or wire (needs two dimensions of 0.8 m or more and one of 2.5 m or more, at most 40 m), and
##             is not batched. Each gets a cached box; its triangle set (Mesh.generate_triangle_mesh) is built the first time the lens is near.
##  - LENS     every frame a piece whose box (grown 1.7 m) holds the lens is tested with 15 rays (centre, corners and edges of the
##             picture, 1.6 m; and six 0.45 m rays round the lens) against its triangles. One hit takes it off the render layers AT
##             ONCE (lens_hide.gd, counted, so cam146 / fix142 can hide the same mesh) and it stays off for 0.6 s after the last hit.
## At most 4 pieces at once; colliders and physics untouched. Cost: a box test per piece per frame (a few hundred), 15 ray tests only
## for the pieces within 1.7 m; nothing allocated per frame after a piece's first use.

const P501 := preload("res://scripts/level/perf501/perf501.gd")
const Device := preload("res://scripts/device.gd")
const LH := preload("res://scripts/level/cam146/lens_hide.gd")
const MAX_HID := 4
const HOLD := 0.6
const REACH := 1.6
const NEAR := 1.7

static func a(f: String) -> bool: return OS.get_cmdline_user_args().has(f)
static func on() -> bool: return not a("--no-cam149") and not Device.phone()

var log_on := a("--cam149-log")
var pieces: Array = []             # { m: MeshInstance3D, box: AABB }
var hid: Dictionary = {}           # instance id -> { m, hold }
var stats := {pieces = 0, hides = 0}
var _rr := 0
var _tris: Dictionary = {}         # Mesh -> TriangleMesh (or null when it has no faces)
var _hit: Dictionary = {}
var _samples: Array[Vector2] = [Vector2(0.5, 0.5), Vector2(0.1, 0.12), Vector2(0.9, 0.12), Vector2(0.1, 0.88), Vector2(0.9, 0.88),
	Vector2(0.5, 0.1), Vector2(0.5, 0.9), Vector2(0.1, 0.5), Vector2(0.9, 0.5), Vector2(0.3, 0.3), Vector2(0.7, 0.3), Vector2(0.3, 0.7), Vector2(0.7, 0.7)]
const AXES := [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]

func _ready() -> void:
	if not on(): set_process(false); return
	process_priority = 133          # right after cam146
	_register.call_deferred()

func _regions() -> Array:
	var d := get_parent().get_node_or_null("Cam146")
	if d != null and d.has_method("_regions"): return d._regions()
	return []

func _register() -> void:
	var L = Game.level
	if L == null: return
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return   # (the spread and the other late files finish their builds first)
	var regs := _regions()
	if regs.is_empty(): return
	var t0 := Time.get_ticks_usec()
	for n in L.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		if m.mesh == null or m.skin != null or m.layers == 0: continue
		var top := L.get_path_to(m).get_name(0)
		var tn := String(top)
		if tn.begins_with("StaticBatches") or tn.begins_with("WorldBeyond") or tn.begins_with("SkyWorld"): continue
		var bx: AABB = m.global_transform * m.get_aabb()
		var c := bx.get_center()
		var inside := false
		for r in regs: if (r as Rect2).has_point(Vector2(c.x, c.z)): inside = true; break
		if not inside: continue
		var s := bx.size
		var mx := maxf(s.x, maxf(s.y, s.z)); var mn := minf(s.x, minf(s.y, s.z))
		var mid := s.x + s.y + s.z - mx - mn
		if mx < 2.5 or mx > 24.0 or mid < 0.8 or s.y < 1.8 or (bx.end.y < 0.6 and s.y < 6.0): continue          # (flat slabs, rails and decks are what Vesk stands and rides on)
		if _skip(m, L): continue
		pieces.append({ m = m, box = bx })
		if not m.has_meta(&"cam149"): m.set_meta(&"cam149", true)       # a note, so the static batcher leaves it alone (a merged piece cannot be taken off the view)
		if a("--cam149-list"): print("[cam149] piece ", L.get_path_to(m), " ", bx.position.snapped(Vector3(.1,.1,.1)), " ", s.snapped(Vector3(.1,.1,.1)))
	stats.pieces = pieces.size()
	if log_on: print("[cam149] %d see-through pieces recorded, %.1f ms" % [pieces.size(), (Time.get_ticks_usec() - t0) / 1000.0])

## characters, things with a body of their own, signs
func _skip(m: Node, L: Node) -> bool:
	var p: Node = m
	for i in 6:
		if p == null or p == L: break
		if p is CollisionObject3D or p is Skeleton3D or p is Label3D: return true
		var lw := String(p.name).to_lower()
		if lw.contains("sign") or lw.contains("label") or lw.contains("poster") or lw.contains("crowd") or lw.contains("folk") or lw.contains("npc"): return true
		for g in [&"targets", &"bots", &"boss", &"npc", &"crowd", &"player"]: if p.is_in_group(g): return true
		p = p.get_parent()
	# a collider anywhere in its holder (a crate with a body beside its model): cam146's job
	var h: Node = m
	for i in 3:
		var up := h.get_parent()
		if up == null or up == L or up.get_child_count() > 8: break
		h = up
	for c in h.find_children("*", "CollisionObject3D", true, false): return true
	return false

var lens_override := Vector3.INF     # the test puts the lens somewhere itself
func _lens(cam: Camera3D) -> Vector3:
	if lens_override != Vector3.INF: return lens_override
	if cam.get_parent() is SpringArm3D:
		var arm := cam.get_parent() as SpringArm3D
		return arm.global_transform * Vector3(0, 0, arm.spring_length)
	return cam.global_position

var _close: Array = []; var _cf := 0; var _cn := -1; var _cat := Vector3.ZERO      # perf501
func _process(dt: float) -> void:
	if pieces.is_empty() and hid.is_empty(): return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var lens := _lens(cam)
	_hit.clear()
	# the cached boxes follow what moves (a swinging load, a slewing crane): 12 pieces re-measured a frame, all of them every ~0.3 s
	var np := pieces.size()
	for k in mini(12, np):
		_rr = (_rr + 1) % np
		var pe: Dictionary = pieces[_rr]
		var pm = pe.m
		if is_instance_valid(pm): 
			pe.box = (pm as MeshInstance3D).global_transform * (pm as MeshInstance3D).get_aabb()
			if P501.ON and not pe.get("near", false) and (pe.box as AABB).grow(NEAR + 7.0).has_point(lens): pe.near = true; _close.append(pe)      # perf501: it came to the lens
	var vs := get_viewport().get_visible_rect().size
	var dirs_ready := false
	var dirs: Array[Vector3] = []
	var from: Array = pieces
	if P501.ON:       # perf501: the pieces the lens could reach before the next look round
		_cf -= 1
		if _cf <= 0 or _cn != np or lens.distance_squared_to(_cat) > 9.0:
			_cf = 20; _cn = np; _cat = lens; _close.clear()
			for e in pieces:
				e.near = (e.box as AABB).grow(NEAR + 7.0).has_point(lens)
				if e.near: _close.append(e)
		from = _close
		if P501.CHECK:
			for e in pieces: if is_instance_valid(e.m) and (e.box as AABB).grow(NEAR + 3.0).has_point(lens): P501.count("frames", e.near)
	for e in from:
		var mo = e.m
		if not is_instance_valid(mo): continue
		var m: MeshInstance3D = mo
		if not (e.box as AABB).grow(NEAR + 3.0).has_point(lens): continue          # (cached box, 3 m margin for what moves between re-measures)
		var bx: AABB = m.global_transform * m.get_aabb()
		if not bx.grow(NEAR).has_point(lens): continue
		var id := m.get_instance_id()
		if not hid.has(id) and _stands_on(bx): continue
		var tm := _tri(m.mesh)
		if tm == null: continue
		if not dirs_ready:
			dirs_ready = true
			for sp in _samples: dirs.append(cam.project_ray_normal(sp * vs))
		var inv := m.global_transform.affine_inverse()
		var lo := inv * lens
		var hit := false
		for d in dirs:
			if _ray(tm, m, inv, lo, lens, d * REACH): hit = true; break
		if not hit:
			for ax in AXES:
				if _ray(tm, m, inv, lo, lens, (ax as Vector3) * 0.45): hit = true; break
		if hit:
			_hit[id] = true
			if hid.has(id): hid[id].hold = HOLD
			elif hid.size() < MAX_HID:
				LH.hide(m)
				hid[id] = { m = m, hold = HOLD }
				stats.hides += 1
				if log_on: print("[cam149] hides ", m.get_path(), " box ", bx.size.snapped(Vector3(0.1, 0.1, 0.1)))
	if hid.is_empty(): return
	var drop: Array = []
	for id in hid:
		if _hit.has(id): continue
		hid[id].hold -= dt
		if hid[id].hold <= 0.0 or not is_instance_valid(hid[id].m): drop.append(id)
	for id in drop:
		if is_instance_valid(hid[id].m): LH.show(hid[id].m)
		hid.erase(id)

## what Vesk stands on or is inside of is never taken away
func _stands_on(bx: AABB) -> bool:
	var pl: Node3D = Game.player
	if pl == null: return false
	var p := pl.global_position
	return p.y >= bx.end.y - 0.35 and bx.grow(0.3).has_point(Vector3(p.x, bx.position.y + 0.1, p.z))

func _ray(tm: TriangleMesh, m: MeshInstance3D, inv: Transform3D, lo: Vector3, lens: Vector3, v: Vector3) -> bool:
	var lv := inv.basis * v
	var h := tm.intersect_ray(lo, lv)
	if h.is_empty(): return false
	var wp: Vector3 = m.global_transform * (h.position as Vector3)
	return wp.distance_to(lens) <= v.length()

func _tri(mesh: Mesh) -> TriangleMesh:
	if _tris.has(mesh): return _tris[mesh]
	var tm: TriangleMesh = preload("res://scripts/level/spike500/spike500.gd").tri(mesh)     # spike500: made ahead by a worker thread
	_tris[mesh] = tm
	return tm
