extends RefCounted
## cam293 (`--no-cam293` = off): fight camera blocks from beta pass 43, found with cam293_cases.gd (scripted cases, sweeps, a count).
##  - PLAZA (sign board ~24 s, lens under Vesk at the rail end ~30 s): the plaza builds its pieces, then merges their drawing per material
##    into a few big meshes and leaves each original MeshInstance3D with no mesh (areas/plaza.gd), its collider still under it. cam92
##    took that empty parent as the body's drawing, so 77 bodies (the east / west arch pillars, 4 m tall, the stall slats, bollards, ...)
##    counted as props: the boom let the lens into them (props only stop it at 2.4 m) and the "hide" hid an empty node, so the merged
##    drawing filled the picture. cam254, which splits a prop's triangles out of merged meshes so cam92 can hide them, skipped them for
##    the same reason. Now an empty parent is no drawing: cam254 splits them out (and cam92 hides them like any prop); one it can't split
##    is a wall to cam92 (the boom stops short of it, as for any wall). The arch pillars (4 m, holding the arch's roof; split or not the
##    teal strips, capital and lintel round them still fill the picture from inside) are walls too: structural().
static var ON: bool = not OS.get_cmdline_user_args().has("--no-cam293")

## a parent that is a mesh with nothing left to draw (merged away) is no drawing of this body
static func empty_parent(p: Node) -> bool:
	return ON and p is MeshInstance3D and (p as MeshInstance3D).mesh == null

## a body 3.5 m or taller whose drawing was merged away is part of a structure: a wall to the boom, not a prop to slip into
static func structural(body: Node3D, box: AABB) -> bool:
	return ON and empty_parent(body.get_parent()) and box.size.y >= 3.5

## HINT SIGNS (beta pass 44: the plaza's "TWIN LINES ... The near line is cut!" board, 70-90% of the picture for ~0.4 s): a hint sign
## (level_skyharbor.gd hint_sign) has no collider, so cam92 / cam146 never see it and the boom swings the lens right up to the board.
## Each one is a unit for cam187's director (hidden through lens_hide when it covers the picture, like the awnings); its lettering
## (two Label3D) follows the board. Its meshes get a note so the static batcher leaves them separate (hideable).
static var _signs: Array = []
static func register_signs(L: Node) -> int:
	_signs.clear()
	if not ON: return 0
	for l in L.find_children("*", "Label3D", true, false):
		if not l.has_meta("hint"): continue
		var n := l.get_parent()
		if n == null or n == L: continue
		var dup := false
		for u in _signs: if u.root == n: dup = true
		if dup: continue
		var u := { ms = [], lb = [], box = AABB(), name = "hint_sign", root = n, off = false }
		for m in n.find_children("*", "MeshInstance3D", true, false):
			if (m as MeshInstance3D).mesh == null: continue
			m.set_meta(&"cam293", true)
			u.ms.append(m)
		for c in n.get_children(): if c is Label3D: u.lb.append(c)
		if not u.ms.is_empty(): _signs.append(u)
	return _signs.size()

## cam187._refresh adds these (every 2 s)
static func units(_L: Node) -> Array:
	if not ON: return []
	for i in range(_signs.size() - 1, -1, -1):
		if _signs[i].has("root") and not is_instance_valid(_signs[i].root): _signs.remove_at(i)
	return _signs

const O775 := preload("res://scripts/level/o775/o775.gd")     # o775: idle work left out
static var _close_l: Array = []
static var _close_t := 0
static var _close_n := -1
static var _close_at := Vector3.INF

## a board is only ever hidden for standing between the lens and Vesk: the signs near the lens, and any still hidden
static func _close(all: Array) -> Array:
	var cam := (Engine.get_main_loop() as SceneTree).root.get_camera_3d()
	if cam == null: return all
	var at := cam.global_position
	_close_t -= 1
	if _close_t <= 0 or _close_n != all.size() or at.distance_squared_to(_close_at) > 25.0:
		_close_t = 12; _close_n = all.size(); _close_at = at
		_close_l = all.filter(func(u): return u.off or not is_instance_valid(u.root) or not u.root.is_inside_tree() or at.distance_squared_to((u.root as Node3D).global_position) < 40.0 * 40.0)
	if O775.CHECK:
		for u in all:
			if not _close_l.has(u) and not u.ms.is_empty() and is_instance_valid(u.ms[0]): O775.note("cam293", (u.ms[0].layers == 0) == u.off)
	return _close_l

## the lettering follows its board (Cam293Signs node, every frame; a flag change only)
static func sync_labels() -> void:
	const LH := preload("res://scripts/level/cam146/lens_hide.gd")
	for u in (_close(_signs) if O775.ON else _signs):
		if u.ms.is_empty(): continue
		var m = u.ms[0]
		if not is_instance_valid(m): continue
		var off: bool = (m as MeshInstance3D).layers == 0
		if off == u.off: continue
		u.off = off
		for l in u.lb:
			if not is_instance_valid(l): continue
			if off: LH.hide(l)
			else: LH.show(l)

## STACKS (fix-back, beta pass 45: a bale stack across half the Crane Bot fight's picture, Vesk hidden behind it): cam220 made each
## small MultiMesh instance (one scrap bale) its own cam187 unit. cam187 hides a unit when 4+ of its 15 picture rays hit it, and one
## bale of a stack rarely takes 4 by itself even when the stack fills the picture (seed 7 ~16 s: 2 hides in the whole fight). So the
## bales of one multimesh that touch are one unit (a stack, a wall of bales), hidden and shown together. Called once at the end of
## cam220's multimesh pass.
static func stack_mm(units: Array, max_d: float) -> void:
	if not ON: return
	var by := {}
	for u in units:
		if not u.has("mm") or not String(u.name).begins_with("c220mm:"): continue
		if preload("res://scripts/level/save397/save397.gd").ON and not is_instance_valid(u.mm[0].n): continue   # save397: freed by a reload (Quit to Title)
		var k: int = (u.mm[0].n as Object).get_instance_id()
		if not by.has(k): by[k] = []
		by[k].append(u)
	var gone := {}
	for k in by:
		var L: Array = by[k]
		if L.size() < 2: continue
		var grp := range(L.size())
		var find := func(i: int, f: Callable) -> int: return i if grp[i] == i else f.call(grp[i], f)
		for i in L.size():
			for j in range(i + 1, L.size()):
				if not (L[i].box as AABB).grow(0.2).intersects(L[j].box): continue
				var a: int = find.call(i, find); var b: int = find.call(j, find)
				if a == b: continue
				var mb: AABB = (L[a].box as AABB).merge(L[b].box)
				if maxf(mb.size.x, maxf(mb.size.y, mb.size.z)) > max_d: continue
				grp[b] = a
				L[a].mm.append_array(L[b].mm); L[a].box = mb; L[a].c = mb.get_center(); gone[L[b]] = true
	for i in range(units.size() - 1, -1, -1):
		if gone.has(units[i]): units.remove_at(i)
	_stacked = gone.size()
static var _stacked := 0
