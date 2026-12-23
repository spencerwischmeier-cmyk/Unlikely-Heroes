extends RefCounted
## o1017 (2026-12-23, `--no-o1017` = off): what the overnight join added to the load, made cheaper with the same result.
##   poles    g664 looks for thin poles that end in mid-air and read every corner of each tall mesh, the far towers' 36,000 each too.
##            A mesh is given up as soon as its lower end is wider than a pole, and a mesh used many times is read once
##   stones   g813 moves the garden's stepping stones apart, up to 40 rounds of every stone against every other. A stone moves at most
##            MOVE from its place, so only the ones that can ever touch are compared (near())
## `--o1017-log` prints what each took.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-o1017")
static var LOG: bool = OS.get_cmdline_user_args().has("--o1017-log")
const FAR_WORLD := { &"SkyWorld": true, &"Below84": true, &"WorldBeyond": true, &"Under500": true }

## every node under the level but the far world, people and what is hidden: the visible MeshInstance3Ds, in the order g664's own walk has them
static func meshes(L: Node3D) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []; var st: Array = L.get_children()
	while not st.is_empty():
		var n: Node = st.pop_back()
		if n is Node3D and (not n.visible or n is CharacterBody3D): continue
		if FAR_WORLD.has(n.name): continue
		if n.get_child_count() > 0: st.append_array(n.get_children())
		if n is MeshInstance3D and n.mesh != null: out.append(n)
	return out

## the box round the corners of `n`'s mesh below `y`; wider than `wide` = not a pole, the rest is not read. `read`: meshes read so far
static func foot(n: MeshInstance3D, y: float, wide: float, read: Dictionary) -> AABB:
	var m := n.mesh; var id := m.get_instance_id()
	if not read.has(id): read[id] = range(m.get_surface_count()).map(func(s: int) -> PackedVector3Array: return m.surface_get_arrays(s)[Mesh.ARRAY_VERTEX])
	var xf := n.global_transform; var end := AABB(); var first := true
	for vs: PackedVector3Array in read[id]:
		for v: Vector3 in xf * vs:
			if v.y > y: continue
			end = AABB(v, Vector3.ZERO) if first else end.expand(v); first = false
			if end.size.x > wide or end.size.z > wide: return end
	return end if not first else AABB(Vector3.ZERO, Vector3.INF)

## for every i the later j that may come within `gap` of it, though each moves up to `move` from its place
static func near(at: Array[Vector3], r: PackedFloat32Array, gap: float, move: float) -> Array[PackedInt32Array]:
	var out: Array[PackedInt32Array] = []; var n := at.size()
	for i in n:
		var l := PackedInt32Array(); var p := at[i]; var reach := r[i] + gap + move * 2.0 + 0.01
		for j in range(i + 1, n):
			var q := at[j]
			if absf(q.x - p.x) < reach + r[j] and absf(q.z - p.z) < reach + r[j]: l.append(j)
		out.append(l)
	return out
