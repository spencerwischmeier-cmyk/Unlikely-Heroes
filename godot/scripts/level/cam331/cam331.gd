extends RefCounted
## cam331 (`--no-cam331` = off): the camera vs moving things (follow-on from cam325; logger: cam331_log.gd). What the logger found
## across the seven level 1 fights and the boss, and what is done here (each through the existing camera code):
##  - BREAK-APART DEBRIS (the beta's "lens inside a roller's head"): a broken bot's own model parts (a roller's head cap, plates, a
##    hornet's wings) are thrown by scrap_burst.gd and tumble for ~2 s under Main, where no lens director looks. A thrown cap filled the
##    whole picture (15 of 15 rays) in the docks and terrace fights. A thrown model part that comes within 1.8 m in front of the lens
##    (or holds it) is now hidden for the rest of its short life (`debris_hide`; it is debris, not an enemy).
##  - MAGNET CRATES (the beta's "thrown crate_large"): cam160 hides them near the lens but listed them only every 2.5 s, so a crate the
##    boss had just dropped in was not hidden. cam160 now relists when the set of crates changes (checked every 0.25 s).
##  - GIZMART: the shopkeeper robot (GizmartActor, a bobbing model with no collider; the kiosk's collider is smaller) was nobody's unit:
##    the lens went inside it in the plaza fight (26 of 500 frames). Each kiosk's actor is now a cam187 unit.
##  - BREAKABLE CRATES (systems/crates.gd and the area kits' crates, group "crate"): too low for cam146's recorded blocks, so a crate
##    beside the lens covered a third of the picture now and then. Each is a cam187 unit (cam187 never hides what Vesk stands on).
## Live enemies and the boss are never hidden here; they were never inside or at the lens in the runs (only passing across the
## picture for a frame or two), and the boss's parts are cam269's.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-cam331")

const DEBRIS_R := 1.8

## cam187._refresh: the Gizmart actors and the breakable crates as units
static func units(L: Node) -> Array:
	var out := gizmarts(L)
	var keep := {}
	for c in crates(L): crate_unit(c, keep, out)
	crates_done(keep)
	return out

# phase500: the parts of the list, so that cam187 can take it a slice a frame
static func gizmarts(L: Node) -> Array:
	var out: Array = []
	if not ON or L == null: return out
	for k in L.find_children("Gizmart*", "", false, false):
		var a := k.get_node_or_null("GizmartActor")
		if a == null: continue
		var ms := _meshes(a)
		if not ms.is_empty(): out.append({ ms = ms, box = AABB(), name = "gizmart331:" + String(k.name), key = hash("gizmart331:" + String(k.name)) })
	return out

static func crates(L: Node) -> Array:
	return L.get_tree().get_nodes_in_group("crate") if ON and L != null else []

static func crate_unit(c: Node, keep: Dictionary, out: Array) -> void:
	if c.is_in_group("magnet_crate") or not (c is Node3D) or c.get("dead") == true or not c.is_inside_tree(): return
	if P420.ON:      # perf420: a crate's unit is kept while the crate lives (same node, same child count): no mesh search every 2 s
		var id := c.get_instance_id()
		var e: Array = _crates.get(id, [])
		if e.is_empty() or not is_same(e[0], c) or int(e[1]) != c.get_child_count():
			var cm := _meshes(c)
			e = [c, c.get_child_count(), { ms = cm, box = AABB(), name = "crate331:" + String(c.name), key = hash(c) } if not cm.is_empty() else {}]
			_crates[id] = e
		keep[id] = e
		if not (e[2] as Dictionary).is_empty(): out.append(e[2])
		return
	var ms := _meshes(c)
	if not ms.is_empty(): out.append({ ms = ms, box = AABB(), name = "crate331:" + String(c.name), key = hash(c) })

static func crates_done(keep: Dictionary) -> void:
	if P420.ON and ON: _crates = keep

const P420 := preload("res://scripts/level/perf420/perf420.gd")
static var _crates := {}     # perf420: crate instance id -> [crate, child count, unit]

static func _meshes(n: Node) -> Array:
	var ms: Array = []
	for m in n.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh != null and mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY: ms.append(mi)
	return ms

## scrap_burst.gd _process: hide a thrown model part (p.part) that is at or just in front of the lens, for the rest of its life
static func debris_hide(b: Node3D, p: Dictionary) -> void:
	if not ON or p.get("h331", false): return
	var n: Node3D = p.node
	var cam := b.get_viewport().get_camera_3d() if b.is_inside_tree() else null
	if cam == null: return
	var lens := cam.global_position
	var c := n.global_position
	var d := c.distance_to(lens)
	if d > DEBRIS_R + 1.0: return
	var fwd := -cam.global_transform.basis.z
	var inside := false
	if d < DEBRIS_R + 1.0:
		for m in n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else []):
			var mi := m as MeshInstance3D
			if mi.mesh != null and (mi.global_transform * mi.get_aabb()).grow(0.3).has_point(lens): inside = true; break
	if inside or (d < DEBRIS_R and fwd.dot((c - lens) / maxf(d, 0.01)) > 0.2):
		n.visible = false; p.h331 = true

# ---------------------------------------------------------------- big enemies: the boom comes in (never hidden)
## The Crew Chief (a big roller, ~2 m) covered a third or more of the picture for 25-48 frames of the pylon fight and once held the
## lens: the boom ignores every "targets" body by design (bots never push the camera about), and enemies are never hidden. For BIG
## live enemies only (box 1.7 m or more across or 1.9 m tall; not the boss, whose parts are cam269's) the boom now stops 0.35 m short
## of where the line from the pivot to the lens enters the enemy's (0.85-shrunk) box, at once, and lets out again at 3 m/s, so the
## lens sits in front of it and the bot stays drawn. Small bots still pass under the boom as before.
const BIG_W := 1.7
const BIG_H := 1.9
const PULL_GAP := 0.35
const PULL_MIN := 1.1
const LET_OUT := 3.0
static var _boxes := {}          # enemy instance id -> local AABB of its drawn meshes (or AABB() for "small, skip")
static var _cap := INF
static var pulls := 0            # frames the boom was pulled in (logger)

static func _local_box(e: Node3D) -> AABB:
	var id := e.get_instance_id()
	if _boxes.has(id): return _boxes[id]
	var inv := e.global_transform.affine_inverse()
	var bx := AABB(); var first := true
	for m in e.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi.mesh == null: continue
		var b: AABB = inv * (mi.global_transform * mi.get_aabb())
		bx = b if first else bx.merge(b); first = false
	if first or (maxf(bx.size.x, bx.size.z) < BIG_W and bx.size.y < BIG_H): bx = AABB()
	if _boxes.size() > 256: _boxes.clear()
	_boxes[id] = bx
	return bx

## camera_rig.gd, after the boom length is set
static func limit(rig: Node3D, arm: SpringArm3D, length: float, dt: float) -> float:
	if not ON: return length
	var piv := arm.global_position
	var lens: Vector3 = arm.global_transform * Vector3(0, 0, length)
	var best := INF
	for e in preload("res://scripts/level/phys498/phys498.gd").bots(rig.get_tree()):     # phys498: characters only, kept
		if not (e is CharacterBody3D) or e.get("dead") == true or e.is_in_group("boss") or e.is_in_group("crate"): continue
		var en := e as Node3D
		if en.global_position.distance_squared_to(lens) > 49.0: continue
		var lb := _local_box(en)
		if lb.size == Vector3.ZERO: continue
		var sb := AABB(lb.get_center() - lb.size * 0.425, lb.size * 0.85)
		var inv := en.global_transform.affine_inverse()
		var a := inv * piv; var b := inv * lens
		if sb.has_point(a): continue                 # Vesk's shoulder is in it (hugging the bot): nothing sensible to do
		var hit = sb.intersects_segment(a, b)
		if hit == null: continue
		best = minf(best, a.distance_to(hit as Vector3))
	if best < INF:
		_cap = maxf(best - PULL_GAP, PULL_MIN)
		pulls += 1
	elif _cap < INF:
		_cap += LET_OUT * dt
		if _cap >= length: _cap = INF
	return minf(length, _cap)
