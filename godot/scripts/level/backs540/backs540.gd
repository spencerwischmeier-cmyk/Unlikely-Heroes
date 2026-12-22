extends RefCounted
## backs540: level pieces that were built but not drawn, or drawn from the wrong side (`--no-backs540` = as before).
##  - cam254 takes a prop's triangles out of a merged mesh into a mesh of its own. `(array_of_arrays[i] as PackedInt32Array)
##    .append()` appends to a copy, so the new mesh stayed empty: 27 props (water towers, plaza arch pillars, plaza gates,
##    two containers' walls) had a hole. `compact()` also leaves the unused points out, so the piece's bounds are its own.
##  - walk154 swaps a crate pile's plain box for a stepped body while cam254 is moving the pile's mesh under that box; the
##    box was then freed with the mesh in it (13 piles). `swapped()` gives cam254 the new body; `keep()` hands the drawing over.
##  - the mast's cables and hoses were wound inside out (mast_build.tube, mast_look.cable), and one step of its spiral
##    stair used a mirrored box: the lit side was culled and the far inner wall showed.
static var ON := not OS.get_cmdline_user_args().has("--no-backs540")

static var _new_body := {}     # old body's instance id -> the stepped body's instance id

## the arrays with only the points `idx` uses
static func compact(arr: Array, idx: PackedInt32Array) -> Array:
	var n: int = (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var at := PackedInt32Array(); at.resize(n); at.fill(-1)
	var used := PackedInt32Array()
	var ni := PackedInt32Array(); ni.resize(idx.size())
	for i in idx.size():
		var v := idx[i]
		if at[v] < 0: at[v] = used.size(); used.append(v)
		ni[i] = at[v]
	var out := arr.duplicate()
	for k in arr.size():
		if k == Mesh.ARRAY_INDEX or arr[k] == null: continue
		var src = arr[k]
		var stride: int = src.size() / n
		if stride < 1: continue
		var dst = src.duplicate(); dst.resize(used.size() * stride)
		for i in used.size():
			for s in stride: dst[i * stride + s] = src[used[i] * stride + s]
		out[k] = dst
	out[Mesh.ARRAY_INDEX] = ni
	return out

static func swap(old: Node, new_body: Node) -> void:
	if ON: _new_body[old.get_instance_id()] = new_body.get_instance_id()

## the body that stands in for `b` now: itself while it is in the tree, else the one that replaced it (or null)
static func swapped(b: Node) -> Node:
	if b.is_inside_tree(): return b
	var n := instance_from_id(int(_new_body.get(b.get_instance_id(), 0))) as Node
	return n if n != null and n.is_inside_tree() else null

## `body` is about to be freed: what cam254 hung under it goes to `to`, in place
static func keep(body: Node, to: Node3D) -> void:
	if not ON: return
	for c in body.get_children():
		if c is MeshInstance3D and c.has_meta("cam254"): c.reparent(to)
