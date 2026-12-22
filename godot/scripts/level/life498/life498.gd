extends Node
## life498 (2026-12-23, `--no-life498` = off): no react prop on a life43 citizen.
## clip231 with --liberate=all counted a life43 citizen inside a React71 prop at docks (60, 0, 24) on every run (85 at
## the docks stop, 60-64 at the busker stop). It is a Dock Plaza chat pair of frogs (life43 "chat", built at
## (61, 0, 25.95), the frogs 0.62 m either side): react71's plaza cluster put a swing lamp's post at (60.4, 0, 26.0), in
## the left frog. left492 does catch it, but only once the frog has stood still 3 s and crowd488's next 2 s look comes
## round: life43 builds a spot only when Vesk comes within ~45 m, so for the first ~5 s the frog stands in the post and
## then the lamp jumps 1 m in front of him. clip231's probe takes the drawn meshes once at the start of the run, so
## it kept seeing the lamp where it was and counted the frog all stop long.
## Now, once the react systems have placed everything (2 s in, long before anyone is built there):
##  1. every life43 spot with people (chat, vendor, sweep, ladder, fisher) is placed the way life43 will place it (its
##     own `_find` for the floor, the chat pair 0.62 m either side along its yaw), and any react44 / react71 prop whose
##     drawn boxes meet a body there (left492's test, knee to head, with 0.2 m to spare) moves off to the nearest clear
##     spot 0.6-3 m away (floor all round, nothing solid in its footprint: react44's own placement tests) that meets no
##     stand point. Home and all, like crowd488's prop moves.
##  2. as a backstop, each life43 spot is looked at once in the frame after it is built: a react prop on one of its
##     actual citizens moves the same way at once (not after left492's 5 s).
## Spots, citizens, paths and the walk grid are not touched. `--life498-log` prints what moved.
## Nothing is kept by Node or Object: props are the react systems' item dicts, spots are life43's group dicts.

const L492 := preload("res://scripts/level/left492/left492.gd")
const O633 := preload("res://scripts/level/o633/o633.gd")
static var ON := not OS.get_cmdline_user_args().has("--no-life498")
const KINDS := { chat = 1.6, vendor = 2.0, sweep = 1.6, ladder = 1.3, fisher = 0.0 }
const SPARE := 0.2
const H := 1.7
const FOOT := { knock = 0.5, bend = 0.5, puddle = 1.0, lamp = 0.5, bell = 0.5, banner = 2.2, drum = 0.8, vend = 1.0 }

var t := 0.0
var _next := 0.0
var _pre_done := false
var _pts: PackedVector3Array = PackedVector3Array()      # every stand point of every spot (moved props keep off them all)
var _seen: PackedInt64Array = PackedInt64Array()         # per life43 group: instance id of the root last looked at
var _log := OS.get_cmdline_user_args().has("--life498-log")
var stats := { spots = 0, points = 0, pre = 0, built = 0, stuck = 0, us = 0 }

func _process(dt: float) -> void:
	t += dt
	if t < _next: return
	_next = t + 0.25
	var l43: Node = get_parent().get_node_or_null("Life43")
	if l43 == null: set_process(false); return
	var sys := _systems()
	if sys.is_empty(): return
	var t0 := Time.get_ticks_usec()
	if not _pre_done:
		_pre_done = true
		_pre(l43, sys)
	_backstop(l43, sys)
	stats.us += Time.get_ticks_usec() - t0

## the react systems, once each has placed all its props
func _systems() -> Array:
	if O633.ON and not O633.CHECK: return O633.react(get_parent())
	var out: Array = []
	for r in get_parent().get_children():
		if not (r.get_script() and String(r.get_script().resource_path).ends_with("react/react44.gd")): continue
		if not bool((r.get("stats") as Dictionary).get("ready", false)): return []
		out.append(r)
	if O633.CHECK: O633.check("life498 systems", O633.react(get_parent()) == out)
	return out

# ---------------------------------------------------------------- 1. before anyone is built
func _pre(l43: Node, sys: Array) -> void:
	var groups: Array = l43.get("groups")
	for g in groups:
		var d: Dictionary = g.d
		var k := String(d.get("k", ""))
		if not KINDS.has(k): continue
		var pos: Vector3 = d.at
		var clear: float = KINDS[k]
		if not d.get("fixed", false) and clear > 0.0:
			pos = l43._find(d.at, clear)
			if pos == Vector3.INF: continue
		stats.spots += 1
		if k == "chat":
			var side := Basis(Vector3.UP, float(d.get("yaw", 0.0))) * Vector3(0.62, 0, 0)
			_pts.append(pos - side); _pts.append(pos + side)
		else:
			_pts.append(pos)
	stats.points = _pts.size()
	for r in sys:
		for it in r.items:
			if _movable(it): _off(r, it, _pts, "spot")
	if _log: print("[life498] t %.1f: %d life43 spots, %d stand points, %d react props moved off them, %d with no clear spot" % [t, stats.spots, stats.points, stats.pre, stats.stuck])

## as clip231_probe.gd tells one (mem616: without loading that probe in every game)
static func _is_citizen(n: Node) -> bool: return String(n.scene_file_path).get_file().begins_with("cit_")

# ---------------------------------------------------------------- 2. each spot once, the frame after it is built
func _backstop(l43: Node, sys: Array) -> void:
	var groups: Array = l43.get("groups")
	if _seen.size() != groups.size(): _seen.resize(groups.size())
	for i in groups.size():
		var g: Dictionary = groups[i]
		var root = g.get("root")
		if root == null or not is_instance_valid(root) or not (root as Node).is_inside_tree():
			_seen[i] = 0; continue
		var id := (root as Object).get_instance_id()
		if _seen[i] == id: continue
		_seen[i] = id
		var who := PackedVector3Array()
		for n in (root as Node).find_children("*", "Node3D", true, false):
			if _is_citizen(n): who.append((n as Node3D).global_position)
		if who.is_empty(): continue
		var c: Vector3 = (root as Node3D).global_position
		for r in sys:
			for it in r.items:
				if not _movable(it): continue
				var h: Vector3 = L492.prop_root(it).global_position
				if Vector2(h.x - c.x, h.z - c.z).length() > 6.0: continue
				_off(r, it, who, "citizen")

func _movable(it: Dictionary) -> bool:
	if not it.has("home") or not (it.get("node") is Node3D) or it.kind == "puddle" or String(it.get("sub", "")) == "vend": return false
	if int(it.get("state", 0)) != 0: return false      # knocked over: it goes home first
	return L492.prop_root(it).is_inside_tree()

func _meets(bx: Array, pts: PackedVector3Array) -> Vector3:
	for p in pts:
		for o in [Vector3.ZERO, Vector3(SPARE, 0, 0), Vector3(-SPARE, 0, 0), Vector3(0, 0, SPARE), Vector3(0, 0, -SPARE)]:
			if L492.hits(bx, p + o, H): return p
	return Vector3.INF

## move the prop off `pts` if it meets one; true when it moved
func _off(r: Node, it: Dictionary, pts: PackedVector3Array, why: String) -> bool:
	var root: Node3D = L492.prop_root(it)
	var h: Vector3 = root.global_position
	var near := false
	for p in pts:
		if Vector2(h.x - p.x, h.z - p.z).length() < 3.0: near = true; break
	if not near: return false
	var bx := L492.boxes(root)
	var at := _meets(bx, pts)
	if at == Vector3.INF: return false
	var d := _spot(r, it, bx, h, pts)
	if d == Vector3.INF:
		stats.stuck += 1
		if _log: print("[life498] %s %s %s at %s meets a %s at %s, no clear spot" % [r.name, it.kind, it.get("sub", ""), h.snapped(Vector3.ONE * 0.1), why, at.snapped(Vector3.ONE * 0.1)])
		return false
	root.global_position += d
	it.home = (it.home as Vector3) + d
	if it.has("floor_y"): it.floor_y = float(it.floor_y) + d.y
	if it.has("can"): it.can.home = (it.can.home as Vector3) + d
	if why == "spot": stats.pre += 1
	else: stats.built += 1
	if _log: print("[life498] t %.1f: %s %s %s prop %s -> %s (off a life43 %s at %s)" % [t, r.name, it.kind, it.get("sub", ""), h.snapped(Vector3.ONE * 0.1), (h + d).snapped(Vector3.ONE * 0.1), why, at.snapped(Vector3.ONE * 0.1)])
	return true

## the nearest clear spot: the move, from the prop's floor to the new spot's floor
func _spot(r: Node, it: Dictionary, bx: Array, h: Vector3, pts: PackedVector3Array) -> Vector3:
	var sub := String(it.get("sub", ""))
	var kind: String = sub if FOOT.has(sub) else String(it.kind)
	var f0 := float(it.get("floor_y", h.y))
	var k2: String = kind if kind in ["lamp", "bell", "banner", "vend", "drum"] else "knock"
	var all := _pts.duplicate(); all.append_array(pts)
	for d in [0.6, 0.9, 1.2, 1.6, 2.0, 2.5, 3.0]:
		for k in 12:
			var ang := TAU * k / 12.0
			var q := Vector3(h.x, f0, h.z) + Vector3(cos(ang), 0, sin(ang)) * float(d)
			var fy: float = r._floor(q, f0)
			if fy == INF or absf(fy - f0) > 0.15: continue
			q.y = fy
			if not r._clear(q, float(FOOT.get(kind, 0.8)), k2): continue
			var mv := Vector3(q.x - h.x, fy - f0, q.z - h.z)
			var moved: Array = []
			for b in bx: moved.append(AABB((b as AABB).position + mv, (b as AABB).size))
			if _meets(moved, all) != Vector3.INF: continue
			return mv
	return Vector3.INF

func _exit_tree() -> void:
	if _log: print("[life498] at exit: %d spots, %d stand points, %d props moved before anyone was built, %d after a build, %d with no clear spot, %d us of work" % [stats.spots, stats.points, stats.pre, stats.built, stats.stuck, stats.us])
