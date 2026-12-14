extends RefCounted
## body414: Vesk's own silhouette on screen, from his skinned mesh. Each sampled vertex is kept in the space of the bone
## that moves it most (the skin's bind pose), so every frame it is carried by the live skeleton: points on his dome,
## shoulders, pack, arms and gun as drawn. They are projected and splatted into a coarse screen grid (cell = CELL px,
## nearest depth per cell, one cell of dilation to close the gaps between samples). coverage() is then the share of a
## screen rectangle whose cells hold Vesk nearer the lens than the thing behind it.

const CELL := 8.0

var sk: Skeleton3D = null
var mi: MeshInstance3D = null
var bones := PackedInt32Array()
var local := PackedVector3Array()
var grid := {}          # Vector2i -> nearest depth (m)
var vp_size := Vector2(1600, 900)    # a 16:9 screen, whatever the window (headless windows are square)
var see := 0.8          # lens distance (m) under which his near dither leaves him see-through (mid of the fade range)
var _cb := Basis(); var _co := Vector3.ZERO; var _f := 1.0

## this frame's lens: projection worked out here for a 16:9 screen at the camera's vertical field of view
func lens(cam: Camera3D) -> void:
	_cb = cam.global_transform.basis.orthonormalized(); _co = cam.global_transform.origin
	_f = vp_size.y * 0.5 / tan(deg_to_rad(cam.fov) * 0.5)

## screen px (x, y) and the distance ahead of the lens (z, <= 0 behind it)
func proj(w: Vector3) -> Vector3:
	var l := _cb.transposed() * (w - _co)
	var z := -l.z
	if z <= 0.05: return Vector3(0, 0, -1)
	return Vector3(vp_size.x * 0.5 + l.x / z * _f, vp_size.y * 0.5 - l.y / z * _f, z)

## n: how many vertices to keep (spread evenly through the mesh's vertex list)
func setup(hero: Node, n: int) -> bool:
	sk = hero.find_child("Skeleton3D", true, false) as Skeleton3D
	if sk == null: return false
	for m in sk.find_children("*", "MeshInstance3D", true, false):
		if (m as MeshInstance3D).skin != null: mi = m; break
	if mi == null: return false
	var skin: Skin = mi.skin
	var bind_of := {}
	for b in skin.get_bind_count():
		var bi := skin.get_bind_bone(b)
		if bi < 0: bi = sk.find_bone(skin.get_bind_name(b))
		bind_of[b] = [bi, skin.get_bind_pose(b)]
	var mesh := mi.mesh
	for s in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bb = arr[Mesh.ARRAY_BONES]; var ww = arr[Mesh.ARRAY_WEIGHTS]
		if bb == null or ww == null: continue
		var per: int = int(bb.size()) / maxi(v.size(), 1)
		var step := maxi(1, v.size() / n)
		for i in range(0, v.size(), step):
			var best := 0; var bw := -1.0
			for k in per:
				if float(ww[i * per + k]) > bw: bw = float(ww[i * per + k]); best = int(bb[i * per + k])
			if not bind_of.has(best): continue
			var e: Array = bind_of[best]
			bones.append(int(e[0])); local.append((e[1] as Transform3D) * v[i])
	return local.size() > 0

## project Vesk into the grid for this frame
func splat(cam: Camera3D) -> void:
	grid.clear()
	lens(cam)
	see = 0.0
	if mi and mi.get_surface_override_material_count() > 0:
		var m := mi.get_surface_override_material(0) as StandardMaterial3D
		if m and m.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_DISABLED:
			see = (m.distance_fade_min_distance + m.distance_fade_max_distance) * 0.5
	var base := sk.global_transform
	var cache := {}
	var cp := cam.global_position
	for i in local.size():
		var b := bones[i]
		var bt: Transform3D
		if cache.has(b): bt = cache[b]
		else: bt = base * sk.get_bone_global_pose(b); cache[b] = bt
		var w: Vector3 = bt * local[i]
		var q := proj(w)
		if q.z <= 0.0: continue
		var s := Vector2(q.x, q.y)
		var d := cp.distance_to(w)
		if d < see: continue       # dithered out more than half: the target shows through
		var k := Vector2i(int(s.x / CELL), int(s.y / CELL))
		if not grid.has(k) or float(grid[k]) > d: grid[k] = d
	# close the gaps between vertices (close up the points spread wider than a cell): an empty cell with 3+ of its 4
	# neighbours drawn is drawn, at their nearest depth; twice
	for _pass in 2:
		var add := {}
		for k: Vector2i in grid:
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var e: Vector2i = k + o
				if grid.has(e) or add.has(e): continue
				var n := 0; var dm := 1e9
				for o2 in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if grid.has(e + o2): n += 1; dm = minf(dm, float(grid[e + o2]))
				if n >= 3: add[e] = dm
		if add.is_empty(): break
		grid.merge(add)

## share (0..1) of rect r (screen px) where Vesk is drawn nearer than depth (m)
func coverage(r: Rect2, depth: float) -> float:
	var x0 := int(floor(r.position.x / CELL)); var x1 := int(floor(r.end.x / CELL))
	var y0 := int(floor(r.position.y / CELL)); var y1 := int(floor(r.end.y / CELL))
	var n := 0; var hit := 0
	for x in range(x0, x1 + 1):
		for y in range(y0, y1 + 1):
			n += 1
			var k := Vector2i(x, y)
			if grid.has(k) and float(grid[k]) < depth: hit += 1
	return float(hit) / maxi(n, 1)

func covered_at(p: Vector2, depth: float) -> bool:
	var k := Vector2i(int(p.x / CELL), int(p.y / CELL))
	return grid.has(k) and float(grid[k]) < depth

## a node's drawn bounds on screen (its visible meshes' boxes, corners projected); empty if behind the lens
func screen_rect(meshes: Array) -> Rect2:
	var r := Rect2(); var any := false
	for m in meshes:
		if not is_instance_valid(m) or not (m as VisualInstance3D).is_visible_in_tree(): continue
		var gb: AABB = (m as VisualInstance3D).global_transform * (m as VisualInstance3D).get_aabb()
		for c in 8:
			var p := gb.get_endpoint(c)
			var q := proj(p)
			if q.z <= 0.0: continue
			var s := Vector2(q.x, q.y)
			if not any: r = Rect2(s, Vector2.ZERO); any = true
			else: r = r.expand(s)
	return r if any else Rect2()
