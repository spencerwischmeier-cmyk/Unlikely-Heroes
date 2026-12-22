extends RefCounted
## frond686 (`--no-frond686` leaves it out; PC only): the leaves and petals of posy596's planters, hanging baskets and
## flower boxes up close. Each was two flat triangles folded along the middle, so a planter you stand beside looked like
## a heap of paper darts. A leaf now widens and narrows in five steps, arches along its middle vein and is shaded
## smoothly; petals are broad with a rounded end. Same plants, places, sizes, colours and materials, same random draws.
## From some 12 m off each leaf is drawn as four triangles again, half of what posy596 drew at any distance.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-frond686") and preload("res://scripts/device.gd").tier() == "pc"
const LEAF := [[0.0, 0.08], [0.2, 0.7], [0.45, 1.0], [0.74, 0.6], [1.0, 0.0]]          # how far along, how wide
const PETAL := [[0.0, 0.18], [0.35, 0.72], [0.68, 1.0], [0.9, 0.72], [1.0, 0.0]]
const FAR := 0.012      # metres of error the far version may show: used once that is under a pixel

## The loose leaves of one surface: corners, and the triangles of the near and the far version.
class Leaves:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var uv := PackedVector2Array(); var tan := PackedFloat32Array()
	var near := PackedInt32Array(); var far := PackedInt32Array()

## One leaf from `root` along `dir`, `ln` long and `half` wide to each side, its top towards `up`. The materials draw both sides.
static func blade(to: Leaves, root: Vector3, dir: Vector3, up: Vector3, ln: float, half: float, droop: float, petal: bool) -> void:
	var side := dir.cross(up).normalized(); var n := side.cross(dir).normalized(); var base := to.v.size()
	var bend := (0.06 + 0.45 * droop) / 0.2475; var rise := bend - droop      # up through the middle, down to the tip
	var shape: Array = PETAL if petal else LEAF; var cup := 0.1 if petal else 0.08
	for i in shape.size():
		var t: float = shape[i][0]; var w: float = shape[i][1]
		var mid := root + dir * ln * t + n * ln * (rise * t - bend * t * t)
		var top := (n - dir * (rise - 2.0 * bend * t)).normalized()
		for k: float in ([-1.0, 0.0, 1.0] if i < shape.size() - 1 else [0.0]):
			to.v.append(mid + side * half * w * k + n * ln * cup * absf(k) * w)
			to.n.append((top - side * k * 0.45 * w).normalized()); to.uv.append(Vector2(0.5 + 0.5 * k * w, t))
			to.tan.append_array([side.x, side.y, side.z, 1.0])
	for i in shape.size() - 2:
		for c in 2:
			var a := base + i * 3 + c
			to.near.append_array([a, a + 3, a + 4, a, a + 4, a + 1])
	var tip := base + (shape.size() - 1) * 3
	to.near.append_array([tip - 3, tip, tip - 2, tip - 2, tip, tip - 1])
	var wide := base + 6      # the widest row
	to.far.append_array([base + 1, wide, wide + 1, base + 1, wide + 1, wide + 2, wide, tip, wide + 1, wide + 1, tip, wide + 2])

## posy596's Parts as one mesh: the solid parts, then the leaves with their far version.
static func mesh(solid: Array, leaves: Array, old: Mesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	for i in solid.size():
		var st: SurfaceTool = solid[i]; var lv: Leaves = leaves[i]
		var arr := st.commit_to_arrays(); var far := {}
		if arr[Mesh.ARRAY_VERTEX] == null or arr[Mesh.ARRAY_VERTEX].is_empty(): arr = []
		else: st.generate_tangents(); arr = st.commit_to_arrays()
		if not lv.v.is_empty():
			if arr.is_empty():
				arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = PackedVector3Array(); arr[Mesh.ARRAY_NORMAL] = PackedVector3Array()
				arr[Mesh.ARRAY_TEX_UV] = PackedVector2Array(); arr[Mesh.ARRAY_TANGENT] = PackedFloat32Array(); arr[Mesh.ARRAY_INDEX] = PackedInt32Array()
			var at: int = arr[Mesh.ARRAY_VERTEX].size(); var ids: PackedInt32Array = arr[Mesh.ARRAY_INDEX]; var less := ids.duplicate()
			for k in lv.near: ids.append(k + at)
			for k in lv.far: less.append(k + at)
			arr[Mesh.ARRAY_VERTEX] += lv.v; arr[Mesh.ARRAY_NORMAL] += lv.n; arr[Mesh.ARRAY_TEX_UV] += lv.uv; arr[Mesh.ARRAY_TANGENT] += lv.tan
			arr[Mesh.ARRAY_INDEX] = ids; far[FAR] = less
		if arr.is_empty(): arr = old.surface_get_arrays(i)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], far)
		out.surface_set_material(i, old.surface_get_material(i))
	return out
