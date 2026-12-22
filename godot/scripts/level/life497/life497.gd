extends Node
## life497 (2026-12-22, `--no-life497` = off): no react prop on the shuttle queue.
## clip231 with --liberate=all saw a citizen inside a React71 prop at the docks cell (70, 34) in every run (69-85
## samples at the docks stop, 54-72 more at the busker stop with life495 on). It is the evacuee in queue slot 7
## (crowd.gd "queue" state, role evac): evac.gd lays the queue's 12 slots down the pier from the boarding steps, and
## react71's Pier A cluster drops its props at random within 7 m of its centre, clear of colliders only, so a swing
## lamp's post landed on the line. The queue state glides people straight between slots and ignores the walk grid,
## and crowd488 / clip231 move react props off still citizens but skip the queue (its people come and go).
## Once the react systems have placed everything, every react44 / react71 prop whose drawn boxes (left492's test: a
## body 0.2 m across, knee to head) meet the queue line (the slots and the straight lines between them, sampled every
## 0.3 m) moves sideways off it: to the nearest spot 0.6-3 m away with floor all round, nothing solid in its
## footprint (react44's own placement test) and no box on the line. Home and all, like crowd488's prop moves. The
## line is checked again every 2 s for the first 10 minutes (clip231 and crowd488 nudge props later).
## Doors, paths, slots and the walk grid are untouched. `--life497-log` prints what moved.
## Nothing is kept by Node or Object: props are the react systems' own item dicts.

const L492 := preload("res://scripts/level/left492/left492.gd")
const O633 := preload("res://scripts/level/o633/o633.gd")
const U371 := preload("res://scripts/level/use371/use371.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-life497")
const STEP := 0.3
const H := 1.7
const EVERY := 2.0
const FOR_S := 600.0
const FOOT := { knock = 0.5, bend = 0.5, puddle = 1.0, lamp = 0.5, bell = 0.5, banner = 2.2, drum = 0.8, vend = 1.0 }

var crowd: Node = null
var line: PackedVector3Array = PackedVector3Array()
var lo := Vector2.ZERO
var hi := Vector2.ZERO
var t := 0.0
var _next := 0.0
var _log := OS.get_cmdline_user_args().has("--life497-log")
var _stuck := {}            # snapped position string -> true (logged once)
var stats := { checks = 0, moved = 0, stuck = 0, us = 0 }

func _process(dt: float) -> void:
	t += dt
	if not _todo.is_empty(): _more(); return
	if t < _next: return
	_next = t + EVERY
	if t > FOR_S:
		if _log: print("[life497] done at %.0f s: %d checks, %d props moved off the queue, %d with no clear spot, %d us of work" % [t, stats.checks, stats.moved, stats.stuck, stats.us])
		set_process(false); return
	if crowd == null:
		crowd = U371.find_crowd(get_tree())
		if crowd == null: return
	if line.is_empty() and not _line(): return
	var sys := _systems()
	if sys.is_empty(): return
	var t0 := Time.get_ticks_usec()
	stats.checks += 1
	if O633.ON: _todo = sys; _at = 0
	else:
		for r in sys: _check(r)
	stats.us += Time.get_ticks_usec() - t0

## o633: the check a few props a frame, one prop by the queue at most (each react system in turn)
var _todo: Array = []
var _at := 0
func _more() -> void:
	var t0 := Time.get_ticks_usec()
	var r = _todo[0]
	var left := O633.QUEUE_N
	while left > 0 and is_instance_valid(r) and _at < r.items.size():
		_at += 1; left -= 1
		if _one(r, r.items[_at - 1]): break
	if not is_instance_valid(r) or _at >= r.items.size(): _todo.pop_front(); _at = 0
	stats.us += Time.get_ticks_usec() - t0

## the queue's slots and the straight lines between them
func _line() -> bool:
	var qs: Array = crowd.get("queue_slots") if crowd.get("queue_slots") != null else []
	if qs.size() < 2: return false
	for i in qs.size():
		var a: Vector3 = qs[i]
		line.append(a)
		if i + 1 < qs.size():
			var b: Vector3 = qs[i + 1]
			var n := int(ceil(a.distance_to(b) / STEP))
			for k in range(1, n): line.append(a.lerp(b, float(k) / n))
	lo = Vector2(INF, INF); hi = -lo
	for p in line:
		lo = Vector2(minf(lo.x, p.x), minf(lo.y, p.z)); hi = Vector2(maxf(hi.x, p.x), maxf(hi.y, p.z))
	if _log: print("[life497] queue line: %d slots, %d samples, x %.1f..%.1f z %.1f..%.1f" % [qs.size(), line.size(), lo.x, hi.x, lo.y, hi.y])
	return true

## the react systems, once each has placed all its props
func _systems() -> Array:
	var out: Array = []
	var lv: Node = crowd.get_parent()
	while lv != null and lv.get_node_or_null("React44") == null and lv.get_node_or_null("React71") == null: lv = lv.get_parent()
	if lv == null: return out
	if O633.ON and not O633.CHECK: return O633.react(lv)
	for r in lv.get_children():
		if not (r.get_script() and String(r.get_script().resource_path).ends_with("react/react44.gd")): continue
		if not bool((r.get("stats") as Dictionary).get("ready", false)): return []
		out.append(r)
	if O633.CHECK: O633.check("life497 systems", O633.react(lv) == out)
	return out

func _on_line(bx: Array, dy := 0.0) -> Vector3:
	for p in line:
		if L492.hits(bx, p + Vector3(0, dy, 0), H): return p
	return Vector3.INF

func _check(r: Node) -> void:
	for it in r.items: _one(r, it)

## one prop; true when it stands by the queue (its drawn boxes were measured)
func _one(r: Node, it: Dictionary) -> bool:
	if not it.has("home") or not (it.get("node") is Node3D) or it.kind == "puddle": return false
	if int(it.get("state", 0)) != 0: return false      # knocked over: it goes home first
	var root: Node3D = L492.prop_root(it)
	if not root.is_inside_tree(): return false
	var h: Vector3 = root.global_position
	if h.x < lo.x - 3.0 or h.x > hi.x + 3.0 or h.z < lo.y - 3.0 or h.z > hi.y + 3.0: return false
	var bx := L492.boxes(root)
	var at := _on_line(bx)
	if at == Vector3.INF: return true
	var d := _spot(r, it, bx, h)
	if d == Vector3.INF:
		var key := str(h.snapped(Vector3.ONE * 0.1))
		if _stuck.has(key): return true
		_stuck[key] = true
		stats.stuck += 1
		if _log: print("[life497] %s %s %s at %s is on the queue line at %s, no clear spot" % [r.name, it.kind, it.get("sub", ""), h.snapped(Vector3.ONE * 0.1), at.snapped(Vector3.ONE * 0.1)])
		return true
	var to := h + d
	root.global_position += d
	if it.has("floor_y"): it.floor_y = float(it.floor_y) + d.y
	it.home = (it.home as Vector3) + d
	if it.has("can"): it.can.home = (it.can.home as Vector3) + d
	stats.moved += 1
	if _log: print("[life497] t %.0f: %s %s %s prop %s -> %s (off the queue line at %s)" % [t, r.name, it.kind, it.get("sub", ""), h.snapped(Vector3.ONE * 0.1), to.snapped(Vector3.ONE * 0.1), at.snapped(Vector3.ONE * 0.1)])
	return true

## the nearest clear spot off the line, sideways first
## (the move, from the prop's floor to the new spot's floor)
func _spot(r: Node, it: Dictionary, bx: Array, h: Vector3) -> Vector3:
	var sub := String(it.get("sub", ""))
	var kind: String = sub if FOOT.has(sub) else String(it.kind)
	var f0 := float(it.get("floor_y", h.y))
	var k2: String = kind if kind in ["lamp", "bell", "banner", "vend", "drum"] else "knock"
	for d in [0.6, 0.9, 1.2, 1.6, 2.0, 2.5, 3.0]:
		for ang in [0.0, PI, 0.5, PI - 0.5, -0.5, PI + 0.5, 1.0, PI - 1.0, -1.0, PI + 1.0, PI * 0.5, -PI * 0.5]:
			var q := Vector3(h.x, f0, h.z) + Vector3(cos(ang), 0, sin(ang)) * float(d)
			var fy: float = r._floor(q, f0)
			if fy == INF or absf(fy - f0) > 0.15: continue
			q.y = fy
			if not r._clear(q, float(FOOT.get(kind, 0.8)), k2): continue
			var mv := Vector3(q.x - h.x, fy - f0, q.z - h.z)
			var moved: Array = []
			for b in bx: moved.append(AABB((b as AABB).position + mv, (b as AABB).size))
			if _on_line(moved) != Vector3.INF: continue
			return mv
	return Vector3.INF
