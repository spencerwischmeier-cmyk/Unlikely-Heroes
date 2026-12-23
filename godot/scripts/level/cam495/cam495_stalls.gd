extends RefCounted
## cam495, part 7 (`--no-cam495` = off, `--cam495-no-stalls` this part only; PC / web): beta pass 67, finding 2. In the Market Terrace
## fight the boom was under 1.6 m for 30-58% of the time and Vesk out of the picture for up to 4 s: the fight goes on between the
## stalls, crates, barrows and rails, each a solid box, and the boom stopped on whichever stood behind him.
## Like cam467 in the boss arena, these pieces are left out of the boom's casts while there are enemies about; the lens-cover
## director (cam187) hides one the lens is in or behind. Houses, arch pillars, floors and what he stands on still stop the lens.
##   scan()     (called by cam495_units' scan, once, spread over frames) the bodies, and for the ones drawn as pieces of big
##              multimeshes (the four stalls with their goods and canopies, the pergola posts) one hideable unit each; the
##              others are cam220 units already
##   boom_ex()  camera_rig, one line after post474's
## Colliders, enemies and damage are untouched.
const C495 := preload("res://scripts/level/cam495/cam495.gd")
const C444 := preload("res://scripts/level/cam444/cam444.gd")
const C220 := preload("res://scripts/level/cam220/cam220.gd")
const H241 := preload("res://scripts/level/hitch241/hitch241.gd")
const O953 := preload("res://scripts/level/o953/o953.gd")      # o953: its looks through the level are spread over frames
const AREAS := ["terrace"]
const GROW := 6.0
const TOP := 3.5              # m over the terrace floor: a stall's canopy is the tallest piece passed
const SPAN := 4.2
const NEAR_BOTS := 40.0
const HOLD := 2.0             # s it stays on after the last enemy
static var ON: bool = C495.ON and not OS.get_cmdline_user_args().has("--cam495-no-stalls")
static var FORCE: bool = OS.get_cmdline_user_args().has("--cam495-fight")       # (dev: as if enemies were about)
static var UP: bool = ON and not OS.get_cmdline_user_args().has("--cam495-no-up")
static var _up_f := -99
static var bodies: Array = []       # [rid, AABB]
static var units: Array = []
static var _rects: Array = []
static var _bx: Array[RID] = []
static var _bx_src: Array[RID] = []
static var _bx_f := -99
static var _bot_ms := -100000       # when an enemy was last near
static var _chk_ms := 0

static func reset() -> void:
	bodies = []; units = []; _rects = []; _bx = []; _bx_src = []; _bx_f = -99; _bot_ms = -100000; _chk_ms = 0

## a piece the boom may pass
static func _piece(a: AABB) -> bool:
	var foot := maxf(a.size.x, a.size.z)
	var thin := minf(a.size.x, a.size.z)
	if a.position.y < -0.3 or a.size.y < 0.35: return false                             # the floor and its edges
	if thin <= 0.3 and a.size.y <= 1.5 and a.end.y <= 2.4: return true                  # a rail (any length)
	if foot <= 0.35: return true                                                        # a lamp or pergola post
	return foot <= SPAN and a.end.y <= TOP                                              # a stall, canopy, crate, barrow, planter

static func scan(L: Node) -> void:
	if not ON: return
	var isl = L.get("islands")
	if not (isl is Dictionary): return
	for k in AREAS: if isl.get(k) is Rect2: _rects.append((isl[k] as Rect2).grow(GROW))
	if _rects.is_empty(): return
	var found: Array = []
	var groups: Array = []             # { par, box }: the bodies of one stall together
	for b in await O953.list(L, "StaticBody3D"):
		if H241.busy():
			await H241.wait()
			if not is_instance_valid(L): return
		if not is_instance_valid(b): continue
		var sb := b as StaticBody3D
		if not (sb.collision_layer & 1) or not sb.is_inside_tree() or not C220._in(_rects, sb.global_position if sb.global_position != Vector3.ZERO else _mid(sb)): continue
		var bs := C444._shape_boxes(sb)
		if bs.is_empty() or not bs.all(_piece): continue
		var a: AABB = bs[0]
		for i in range(1, bs.size()): a = a.merge(bs[i])
		if not C220._in(_rects, a.get_center()): continue
		found.append([sb.get_rid(), a])
		var g: Dictionary = {}
		for e in groups:
			if e.par != sb.get_parent(): continue
			var m: AABB = (e.box as AABB).merge(a)
			if _over(e.box, a) and maxf(m.size.x, m.size.z) <= SPAN + 0.3: g = e; break
		if g.is_empty(): groups.append({ par = sb.get_parent(), box = a, mm = [] })
		else: g.box = (g.box as AABB).merge(a)
	# the drawing no unit has yet: multimesh pieces inside those boxes (cam220 lists its own first)
	for i in 1800:
		if not C220.ON or C220._done: break
		await L.get_tree().process_frame
		if not is_instance_valid(L): return
	var listed := {}
	for u in C220._units: for e in u.get("mm", []): if is_instance_valid(e.n): listed["%d:%d" % [(e.n as Object).get_instance_id(), e.i]] = true
	if not is_instance_valid(L) or not L.is_inside_tree(): return       # (the level was left during the look before)
	for n in await O953.list(L, "MultiMeshInstance3D"):
		if H241.busy():
			await H241.wait()
			if not is_instance_valid(L): return
		if not is_instance_valid(n): continue
		var mmi := n as MultiMeshInstance3D
		var mm := mmi.multimesh
		if mm == null or mm.mesh == null or mmi.layers == 0 or mm.instance_count > 512 or C220._skip(L, mmi): continue
		var ma: AABB = mm.mesh.get_aabb()
		for i in mm.instance_count:
			var xf: Transform3D = mm.get_instance_transform(i)
			var bx: AABB = mmi.global_transform * xf * ma
			var c := bx.get_center()
			if not C220._in(_rects, c) or maxf(bx.size.x, bx.size.z) > SPAN + 0.3 or (bx.size.y < 0.05 and c.y < 0.08): continue       # (ground marks stay)
			if listed.has("%d:%d" % [mmi.get_instance_id(), i]): continue
			for g in groups:
				var gb: AABB = g.box
				if maxf(gb.size.x, gb.size.z) > SPAN + 0.3 or not gb.grow(0.5).has_point(c): continue       # (rails: thin bars, they stay drawn)
				(g.mm as Array).append({ n = mmi, i = i, xf = xf, g = mmi.global_transform * xf, b = bx })
				break
	var us: Array = []
	for g in groups:
		if (g.mm as Array).is_empty(): continue
		if (g.mm as Array).size() >= 20: _take(g)
		var bx: AABB = g.mm[0].b
		for e in g.mm: bx = bx.merge(e.b); (e as Dictionary).erase("b")
		var u := { ms = [], c495 = true, mm = g.mm, lb = [], box = bx, c = bx.get_center(), name = "c495:stall", key = hash("c495s:%d:%d" % [(g.mm[0].n as Object).get_instance_id(), g.mm[0].i]) }
		if maxf(bx.size.x, bx.size.z) <= 0.6 and bx.size.y >= 2.0: u.thin = true
		us.append(u)
	units = us
	bodies = found
	if OS.get_cmdline_user_args().has("--cam187-log"):
		print("[cam495] boom passes %d stall / prop bodies, %d units" % [bodies.size(), units.size()])
		for u in units: print("[cam495] unit ", (u.c as Vector3).snapped(Vector3.ONE * 0.1), " ", (u.box as AABB).size.snapped(Vector3.ONE * 0.1), " pieces ", u.mm.size())

## a stall's front cloth and board are small multimeshes, so cam220 has them as units of their own: they go with the stall instead
static func _take(g: Dictionary) -> void:
	var gb := (g.box as AABB).grow(0.5)
	for i in range(C220._units.size() - 1, -1, -1):
		var u: Dictionary = C220._units[i]
		if not String(u.name).begins_with("c220mm:") or not (u.ms as Array).is_empty() or not gb.encloses(u.box): continue
		for e in u.mm:
			e.b = (e.g as Transform3D) * (e.n as MultiMeshInstance3D).multimesh.mesh.get_aabb()
			(g.mm as Array).append(e)
		C220._units.remove_at(i)

static func _mid(sb: StaticBody3D) -> Vector3:
	var bs := C444._shape_boxes(sb)
	return (bs[0] as AABB).get_center() if not bs.is_empty() else Vector3.ZERO

static func _over(a: AABB, b: AABB) -> bool:
	return Rect2(a.position.x, a.position.z, a.size.x, a.size.z).intersects(Rect2(b.position.x, b.position.z, b.size.x, b.size.z))

## enemies about (looked up a few times a second), or were until a moment ago
static func _fight(p: Vector3) -> bool:
	if FORCE: return true
	var now := Time.get_ticks_msec()
	if now - _chk_ms > 300:
		_chk_ms = now
		for b in Game.player.get_tree().get_nodes_in_group(&"bots"):
			if is_instance_valid(b) and b.get("dead") != true and (b as Node3D).global_position.distance_to(p) < NEAR_BOTS: _bot_ms = now; break
	return now - _bot_ms < int(HOLD * 1000.0)

## cam444: its looking-up lift (the lens clears the floor without losing Vesk off the bottom of the picture) works in this fight too:
## with the stalls passed, looking up at the hornets was what still took him out of the picture (77% of those frames)
static func up() -> bool:
	return UP and absi(Engine.get_process_frames() - _up_f) <= 2

static func boom_ex(rig: Node3D, ex: Array[RID]) -> Array[RID]:
	if not ON or bodies.is_empty() or Game.player == null: return ex
	var p: Vector3 = Game.player.global_position
	_up_f = -99
	if not C220._in(_rects, p) or C495._swinging(rig) or not _fight(p): return ex
	var f := Engine.get_process_frames()
	_up_f = f
	if f - _bx_f < 6 and f >= _bx_f and _bx_src == ex: return _bx
	_bx_f = f; _bx_src = ex
	_bx = ex.duplicate()
	for e in bodies:
		var a: AABB = e[1]
		if p.y >= a.end.y - 0.35 and a.grow(0.3).has_point(Vector3(p.x, a.position.y + 0.1, p.z)): continue     # what he stands on
		_bx.append(e[0])
	return _bx
