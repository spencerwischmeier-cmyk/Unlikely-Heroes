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

## the lettering follows its board (Cam293Signs node, every frame; a flag change only)
static func sync_labels() -> void:
	const LH := preload("res://scripts/level/cam146/lens_hide.gd")
	for u in _signs:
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
