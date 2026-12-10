extends Node
## cam187 (`--no-cam187` = off; `--cam187-log` prints what it hides; PC / web only, the phone build is not touched): the fight camera never
## has a big near prop across the picture. Beta pass 39: in the docks fight a teal container covered the left half of the view while Vesk
## hugged it (and one frame was solid dark brown, the lens inside a prop), and in the plaza fight a striped stall awning filled a third of the
## screen. cam146 clears what touches the lens or blocks the line to Vesk, cam160 the loose props; neither looks at how much of the PICTURE
## a near prop takes, and the stall awnings (thin cloth slats, merged into the static batches) were not hideable at all. This adds:
##  - UNITS    cam146's recorded blocks (containers, stacks, crates: all the meshes of one body) and the stall / shop awnings (the thin overhead
##             cloth slats and their valances, one unit per stall; found by their cloth material, given a note so the static batcher leaves
##             them separate; at most 120 pieces).
##  - COVER    every frame the units whose box (grown 5 m) holds the lens are tested with 15 rays through the picture (centre, corners, edges,
##             4.6 m, against their real triangles). Four or more rays that hit a unit nearer than Vesk, or the lens inside one, take it off
##             the render layers AT ONCE (lens_hide.gd, counted, so cam146 / cam149 / cam160 / fix142 can hold the same mesh) and it stays off
##             for 0.6 s after the view is clear, and while the lens is within 1.2 m of its box (no pop at the lens).
##  - NEVER    what Vesk stands on, and at most 10 units at a time. Colliders and physics are untouched.
## The low camera behind a flying enemy is camera_rig.gd's `_lift187` (the pivot rises as the view pitches up, so the lens stays about 0.9 m
## above his feet instead of sitting on the floor under the flyer). Cost: a box test per unit per frame, rays only for the few units near
## the lens; nothing allocated per frame after a mesh's first use. Dev tools: scripts/level/cam187/cam187_probe.gd.

const Device := preload("res://scripts/device.gd")
const LH := preload("res://scripts/level/cam146/lens_hide.gd")
const P193 := preload("res://scripts/level/perf193/perf193.gd")
const MAX_HID := 10
const HOLD := 0.6
const REACH := 4.6
const NEAR := 5.0
const COVER_N := 4

static func a(f: String) -> bool: return OS.get_cmdline_user_args().has(f)
static func on() -> bool: return not a("--no-cam187") and not Device.phone()

var log_on := a("--cam187-log")
var awnings: Array = []             # { ms: Array, box: AABB, name: String }
var hid: Dictionary = {}            # key -> { u, hold }
var stats := {awnings = 0, hides = 0, cover_hides = 0, inside_hides = 0}
var _tris: Dictionary = {}
var _pl: Node3D
var _rt := 0.0
var _units: Array = []              # awnings + cam146 blocks, rebuilt every 2 s
var _dirs: Array[Vector3] = []
var _hit := {}
const SAMPLES: Array[Vector2] = [Vector2(0.5, 0.5), Vector2(0.1, 0.12), Vector2(0.9, 0.12), Vector2(0.1, 0.88), Vector2(0.9, 0.88),
	Vector2(0.3, 0.3), Vector2(0.7, 0.3), Vector2(0.3, 0.7), Vector2(0.7, 0.7), Vector2(0.5, 0.15), Vector2(0.5, 0.85),
	Vector2(0.15, 0.5), Vector2(0.85, 0.5), Vector2(0.3, 0.5), Vector2(0.7, 0.5)]
const AXES := [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]

func _ready() -> void:
	if not on(): set_process(false); return
	process_priority = 135            # after cam146 / cam149 / cam160
	_register.call_deferred()

## the thin cloth pieces overhead (stall roofs, shop canopies, their valances): one unit per parent
func _register() -> void:
	var L = Game.level
	if L == null: return
	var groups: Dictionary = {}
	var n_all := 0
	for n in L.find_children("*", "MeshInstance3D", true, false):
		var m := n as MeshInstance3D
		if m.mesh == null or m.skin != null or m.layers == 0 or n_all >= 120: continue
		var top := String(L.get_path_to(m).get_name(0))
		if top.begins_with("StaticBatches") or top.begins_with("WorldBeyond") or top.begins_with("SkyWorld"): continue
		var mat := m.get_active_material(0)
		if not (mat is BaseMaterial3D): continue
		var tex := (mat as BaseMaterial3D).albedo_texture
		if tex == null or not String(tex.resource_path).ends_with("cloth_albedo.png"): continue
		var bx: AABB = m.global_transform * m.get_aabb()
		var s := bx.size
		if bx.position.y < 1.6 or maxf(s.x, maxf(s.y, s.z)) > 12.0 or minf(s.x, minf(s.y, s.z)) > 0.8: continue          # (overhead and thin: a roof slat, a valance, a banner)
		var p := m.get_parent()
		if p == null: continue
		var key := m.get_instance_id() if (p == L or p.get_child_count() > 40) else p.get_instance_id()          # (a piece merged straight under the level is a unit of its own)
		if not groups.has(key): groups[key] = { ms = [], box = bx, name = String(m.name if p == L else p.name) }
		groups[key].ms.append(m)
		groups[key].box = (groups[key].box as AABB).merge(bx)
		n_all += 1
		if not m.has_meta(&"cam187"): m.set_meta(&"cam187", true)       # a note, so the static batcher leaves it alone
	for k in groups: awnings.append(groups[k])
	stats.awnings = awnings.size()
	if log_on: print("[cam187] %d awning units, %d pieces kept out of the batcher" % [awnings.size(), n_all])

func _refresh() -> void:
	_units.clear()
	_units.append_array(awnings)
	var d := get_parent().get_node_or_null("Cam146") if get_parent() else null
	if d != null and d.get("blocks") != null:
		for rid in d.blocks:
			var e: Dictionary = d.blocks[rid]
			var ms: Array = e.ms
			if ms.is_empty() or not is_instance_valid(e.n): continue
			_units.append({ ms = ms, box = AABB(), name = String((e.n as Node).name), blk = true })

func _lens(cam: Camera3D) -> Vector3:
	if cam.get_parent() is SpringArm3D:
		var arm := cam.get_parent() as SpringArm3D
		return arm.global_transform * Vector3(0, 0, arm.spring_length)
	return cam.global_position

func _box(u: Dictionary) -> AABB:
	var first := true
	var box := AABB()
	for m in u.ms:
		if not is_instance_valid(m): continue
		var g := m as MeshInstance3D
		var bx: AABB = g.global_transform * g.get_aabb()
		box = bx if first else box.merge(bx)
		first = false
	return box

func _process(dt: float) -> void:
	if _pl == null:
		_pl = Game.player
		if _pl == null: return
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	_rt -= dt
	if _rt <= 0.0:
		_rt = 2.0
		_refresh()
	var lens := _lens(cam)
	var vc := _pl.global_position + Vector3(0, 1.0, 0)
	var dv := lens.distance_to(vc)
	_hit.clear()
	var dirs_ready := false
	for u in (P193.near_units(_units, lens, NEAR) if P193.ON else _units):   # perf193: only the units near the lens
		var bx: AABB = P193.unit_box(u) if P193.ON else _box(u)
		u.box = bx
		if bx.size == Vector3.ZERO or not bx.grow(NEAR).has_point(lens): continue
		var key := hash(u.ms[0]) if is_instance_valid(u.ms[0]) else 0
		var held: bool = hid.has(key)
		if not held and _stands_on(bx): continue
		if not dirs_ready:
			dirs_ready = true
			_dirs.clear()
			var vs := get_viewport().get_visible_rect().size
			for sp in SAMPLES: _dirs.append(cam.project_ray_normal(sp * vs))
		var hits := 0
		var inside := false
		if bx.has_point(lens): inside = _inside(u, lens)
		if not inside:
			for d in _dirs:
				if _ray_unit(u, lens, d, minf(REACH, maxf(dv - 0.3, 0.5))): hits += 1
		if inside or hits >= COVER_N:
			_hit[key] = true
			if held: hid[key].hold = HOLD
			elif hid.size() < MAX_HID:
				for m in u.ms: if is_instance_valid(m): LH.hide(m)
				hid[key] = { u = u, hold = HOLD }
				stats.hides += 1
				if inside: stats.inside_hides += 1
				else: stats.cover_hides += 1
				if log_on: print("[cam187] hides ", u.name, " rays %d inside %s box %s" % [hits, inside, bx.size.snapped(Vector3(.1, .1, .1))])
	if hid.is_empty(): return
	var drop: Array = []
	for key in hid:
		if _hit.has(key): continue
		var e: Dictionary = hid[key]
		if (e.u.box as AABB).grow(1.2).has_point(lens):
			e.hold = maxf(e.hold, 0.1)
			continue
		e.hold -= dt
		if e.hold <= 0.0: drop.append(key)
	for key in drop:
		for m in hid[key].u.ms: if is_instance_valid(m): LH.show(m)
		hid.erase(key)

## what Vesk stands on is never taken away
func _stands_on(bx: AABB) -> bool:
	var p := _pl.global_position
	return p.y >= bx.end.y - 0.35 and bx.grow(0.3).has_point(Vector3(p.x, bx.position.y + 0.1, p.z))

func _tri(mesh: Mesh) -> TriangleMesh:
	if _tris.has(mesh): return _tris[mesh]
	var tm: TriangleMesh = mesh.generate_triangle_mesh()
	_tris[mesh] = tm
	return tm

## does the ray from the lens hit one of the unit's pieces within `reach`?
func _ray_unit(u: Dictionary, lens: Vector3, d: Vector3, reach: float) -> bool:
	for mo in u.ms:
		if not is_instance_valid(mo): continue
		var m := mo as MeshInstance3D
		if m.layers == 0 and not hid.has(hash(u.ms[0])): continue
		var tm := _tri(m.mesh)
		if tm == null: continue
		var inv := m.global_transform.affine_inverse()
		var h := tm.intersect_ray(inv * lens, inv.basis * d)
		if h.is_empty(): continue
		if (m.global_transform * (h.position as Vector3)).distance_to(lens) <= reach: return true
	return false

## the lens is inside a closed piece of the unit (rays out in 5+ of 6 directions hit its faces)
func _inside(u: Dictionary, lens: Vector3) -> bool:
	for mo in u.ms:
		if not is_instance_valid(mo): continue
		var m := mo as MeshInstance3D
		var bx: AABB = m.global_transform * m.get_aabb()
		if not bx.has_point(lens): continue
		var tm := _tri(m.mesh)
		if tm == null: continue
		var inv := m.global_transform.affine_inverse()
		var cnt := 0
		for ax in AXES:
			if not tm.intersect_ray(inv * lens, inv.basis * (ax as Vector3)).is_empty(): cnt += 1
		if cnt >= 5: return true
	return false
