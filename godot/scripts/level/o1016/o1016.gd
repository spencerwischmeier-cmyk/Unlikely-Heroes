extends RefCounted
## o1016 (2026-12-23): the biggest new long frames of a whole story run on main after PR 593. PC only, `--no-o1016` = as before.
##   l882   which lookout spots stand inside a prop: every spot asked every prop of the level, 124 ms in one frame (cloud) about
##          20 s after a load. Now each asks the props near it: by_cell() below.
##   chief  as the Crew Chief drops in, chief423 lists what stands on his deck: up to nine searches of the whole level and every rivet
##          of it, about 80 ms in one frame. Now one search, SLICE_US a frame (chief_finds, Turn): done well before he lands.
##   i881   (not a long frame) quitting while it reads the small props' shapes, for a few seconds after a load, crashed the game as
##          it closed. It waits for the one it has begun (i881._end).
const F := preload("res://scripts/level/o838/o838.gd")       # frame() ends with its node
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o1016") and preload("res://scripts/device.gd").tier() == "pc"
const CELL := 4.0
const SLICE_US := 3000


static func cell(p: Vector3) -> Vector2i: return Vector2i(floori(p.x / CELL), floori(p.z / CELL))

## i656's things by every cell that they (with the half metre l882 allows around them) reach into, seen from above
static func by_cell(things: Array) -> Dictionary:
	var out := {}
	for e: Dictionary in things:
		if e.has("line"): continue
		var r := float(e.rad) + 0.5; var at: Vector3 = e.at
		var a := cell(at - Vector3(r, 0, r)); var b := cell(at + Vector3(r, 0, r))
		for x in range(a.x, b.x + 1):
			for z in range(a.y, b.y + 1):
				var k := Vector2i(x, z)
				if out.has(k): out[k].append(e)
				else: out[k] = [e]
	return out

## ---- the Crew Chief's deck

## `if o.over() and not await o.next(): return` in a loop: a slice a frame, false when the node has left the tree
class Turn:
	var n: Node
	var t0 := Time.get_ticks_usec()
	func _init(node: Node) -> void: n = node
	func over() -> bool: return Time.get_ticks_usec() - t0 > SLICE_US
	func next() -> bool:
		if not await F.frame(n): return false
		t0 = Time.get_ticks_usec()
		return true

## -> {bodies: every StaticBody3D there is}, and each big unit gets its `trim` (chief423._trim says what that is). {} if the level went.
static func chief_finds(c: Node, L: Node) -> Dictionary:
	var o := Turn.new(c); var bodies: Array = []; var edges: Array = []
	for k in _tops(c.get_tree().root, L):
		if o.over() and not await o.next(): return {}
		if not is_instance_valid(k): continue
		if k is StaticBody3D: bodies.append(k)
		bodies.append_array((k as Node).find_children("*", "StaticBody3D", true, false))
		for m: Node in [k] + (k as Node).find_children("*", "MultiMeshInstance3D", true, false):
			var nm := String(m.name)
			if m is MultiMeshInstance3D and (nm.begins_with("L47_") or nm.begins_with("L52_rim")): edges.append(m)
	var big: Array = []           # [unit, the box its edge pieces are in, its trim]
	for rid in c.units:
		var bx: AABB = c.units[rid].box
		if c.F669 and bx.size.x >= 5.0 and bx.size.z >= 5.0: big.append([rid, AABB(bx.position - Vector3(0.15, 0.05, 0.15), bx.size + Vector3(0.3, 0.1, 0.3)), []])
	if not big.is_empty():
		for m in edges:
			if not is_instance_valid(m): continue
			var xs: Array = m.get_meta("xf669", m.get_meta("xforms", [])); var at: Transform3D = m.global_transform
			if xs.size() != m.multimesh.instance_count: continue
			for i in xs.size():
				if i & 63 == 63 and o.over():
					if not await o.next(): return {}
					if not is_instance_valid(m): break
				var g: Transform3D = at * (xs[i] as Transform3D)
				for u: Array in big:
					if (u[1] as AABB).has_point(g.origin) and g.basis.get_scale().length() < 3.5: u[2].append({"n": m, "i": i, "xf": xs[i]})
	for u: Array in big:
		c.units[u[0]].trim = u[2]
		if c.hid.has(u[0]): _hide(u[2])       # (the deck itself went out of the view while this was looking)
		if c.log_on: print("[chief423] unit %s edge pieces %d" % [c.units[u[0]].name, u[2].size()])
	return {"bodies": bodies}

static func _hide(trim: Array) -> void:
	for e: Dictionary in trim:
		if is_instance_valid(e.n): (e.n as MultiMeshInstance3D).multimesh.set_instance_transform(int(e.i), Transform3D(Basis().scaled(Vector3(0.0001, 0.0001, 0.0001)), (e.xf as Transform3D).origin))

## the nodes under `n`, the level taken apart into its children, so that no single search is a long one
static func _tops(n: Node, L: Node) -> Array:
	var out: Array = []
	for k in n.get_children():
		if k == L or k.is_ancestor_of(L): out.append_array(_tops(k, L))
		else: out.append(k)
	return out
