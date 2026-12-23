extends SceneTree
## Makes o893_<model>.res, the light far versions o893.gd puts into the dock robot and the truss (dev only):
## `godot --headless --path . -s res://scripts/level/o893/o893_bake.gd`, about a minute. No credits: everything comes from the models themselves.
## The import can't thin these two, because their texture is cut into thousands of small islands and it may not break one up. Here the corners at
## one place are joined first, then thinned. Each face that is left gets the one spot of the model's own texture whose colour, roughness and
## metal come closest to the average of the part it stands for, so the far version needs no texture and no material of its own.
const O893 := preload("res://scripts/level/o893/o893.gd")
const WANT := { "docks/dock_bot": [2200, 700], "docks/truss": [4200, 1400] }
const CELL := 0.03
const ROUND := { "docks/dock_bot": 0.9, "docks/truss": 0.8 }      # a corner's normal takes in what faces within this of its own side
const SCREEN := { "docks/dock_bot": 0.25 }      # the dark screen above this height keeps its outline: the thinning knows shapes, not colours
const FLAT := Color(0.5, 0.5, 1.0)
var _p := PackedVector3Array(); var _n := PackedVector3Array(); var _uv := PackedVector2Array(); var _grid := {}

func _init() -> void:
	for k: String in WANT: _bake(k)
	quit()

func _bake(k: String) -> void:
	var root: Node = load("res://models/%s.glb" % k).instantiate()
	var m: ArrayMesh = (root.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	var a := m.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var no: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var mat := m.surface_get_material(0) as StandardMaterial3D
	var alb := _img(mat.albedo_texture); var orm := _img(mat.roughness_texture); var nrm := _img(mat.normal_texture)
	# the full model as points
	_p.clear(); _n.clear(); _uv.clear(); _grid.clear()
	for g in range(0, ix.size(), 3):
		var x := ix[g]; var y := ix[g + 1]; var z := ix[g + 2]
		var parts := clampi(ceili(maxf(v[x].distance_to(v[y]), maxf(v[y].distance_to(v[z]), v[x].distance_to(v[z]))) / 0.008), 1, 40)
		for i in parts: for j in parts - i:
			var w := Vector3(i + 1.0 / 3.0, j + 1.0 / 3.0, 0) / parts; w.z = 1.0 - w.x - w.y
			var q := v[x] * w.x + v[y] * w.y + v[z] * w.z; var c := Vector3i((q / CELL).floor())
			if not _grid.has(c): _grid[c] = PackedInt32Array()
			_grid[c].append(_p.size()); _p.append(q); _n.append((no[x] * w.x + no[y] * w.y + no[z] * w.z).normalized()); _uv.append(uv[x] * w.x + uv[y] * w.y + uv[z] * w.z)
	# joined corners
	var at := {}; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var idx := PackedInt32Array(); var pos := PackedVector3Array()
	for n in ix.size():
		var i := ix[n]; var c: Variant = v[i].snapped(Vector3.ONE * 0.0001)
		if SCREEN.has(k):
			var b := n - n % 3; var mid := (v[ix[b]] + v[ix[b + 1]] + v[ix[b + 2]]) / 3.0
			if mid.y > float(SCREEN[k]) and _at(alb, (uv[ix[b]] + uv[ix[b + 1]] + uv[ix[b + 2]]) / 3.0).get_luminance() < 0.3: c = [c]
		if not at.has(c): at[c] = at.size(); st.set_uv(Vector2(1.0 if c is Array else 0.0, 0)); st.add_vertex(v[i])
		idx.append(at[c])
	for f in range(0, idx.size(), 3): if idx[f] != idx[f + 1] and idx[f + 1] != idx[f + 2] and idx[f] != idx[f + 2]: for j in 3: st.add_index(idx[f + j])
	st.generate_normals(); pos = st.commit_to_arrays()[Mesh.ARRAY_VERTEX]      # (this puts the corners in a new order)
	var out := ArrayMesh.new(); var said := []
	for faces: int in WANT[k]:
		var few := st.generate_lod(1.0, faces * 3)
		var P := PackedVector3Array(); var N := PackedVector3Array(); var U := PackedVector2Array(); var T := PackedFloat32Array()
		var off := 0.0; var edge := 0.0
		for f in range(0, few.size(), 3):
			var c: Array[Vector3] = [pos[few[f]], pos[few[f + 1]], pos[few[f + 2]]]
			var face := (c[2] - c[0]).cross(c[1] - c[0]).normalized()
			if face == Vector3.ZERO: continue
			var spots := PackedInt32Array()
			for i in 6: for j in 6 - i:
				var w := Vector3(i + 1.0 / 3.0, j + 1.0 / 3.0, 0) / 6.0; w.z = 1.0 - w.x - w.y
				var s := _near(c[0] * w.x + c[1] * w.y + c[2] * w.z, face)
				if s >= 0: spots.append(s)
			if spots.is_empty(): continue
			var cols := []; var mean := Vector3.ZERO; var mr := Vector2.ZERO
			for s in spots:
				var x := _at(alb, _uv[s]).srgb_to_linear(); var o := _at(orm, _uv[s]); var e := [Vector3(x.r, x.g, x.b), Vector2(o.g, o.b), _at(nrm, _uv[s])]
				cols.append(e); mean += e[0]; mr += e[1]
			mean /= spots.size(); mr /= spots.size()
			var best := INF; var pick := 0
			for i in spots.size():
				var e: Array = cols[i]
				var d := _tone(e[0]).distance_to(_tone(mean)) + 0.25 * (e[1] as Vector2).distance_to(mr) + 0.3 * Vector2(e[2].r - FLAT.r, e[2].g - FLAT.g).length()
				if d < best: best = d; pick = i
			off += _tone(cols[pick][0]).distance_to(_tone(mean)); edge += c[0].distance_to(c[1])
			for q in c:
				var nn := _mean(q, face, ROUND[k]); var t := nn.cross(Vector3.UP if absf(nn.y) < 0.9 else Vector3.RIGHT).normalized()
				P.append(q); N.append(nn); U.append(_uv[spots[pick]]); T.append_array([t.x, t.y, t.z, 1.0])
		var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = P; arr[Mesh.ARRAY_NORMAL] = N; arr[Mesh.ARRAY_TEX_UV] = U; arr[Mesh.ARRAY_TANGENT] = T
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		said.append("%d faces, colour off by %.3f, edge %.3f, %s" % [P.size() / 3, off / (P.size() / 3), edge / (P.size() / 3), _gap(P)])
	out.set_meta("corners", v.size())
	ResourceSaver.save(out, O893.path(k), ResourceSaver.FLAG_COMPRESS)
	print("[o893] %s: %d faces -> %s" % [k, ix.size() / 3, "; ".join(said)]); root.free()

## how far the full model's points are from the far version's (its points, spread the same way)
func _gap(P: PackedVector3Array) -> String:
	var g := {}
	for f in range(0, P.size(), 3):
		var parts := clampi(ceili(maxf(P[f].distance_to(P[f + 1]), maxf(P[f + 1].distance_to(P[f + 2]), P[f].distance_to(P[f + 2]))) / 0.008), 1, 60)
		for i in parts + 1: for j in parts + 1 - i:
			var q := (P[f] * i + P[f + 1] * j + P[f + 2] * (parts - i - j)) / parts; var c := Vector3i((q / CELL).floor())
			if not g.has(c): g[c] = PackedVector3Array()
			g[c].append(q)
	var d := []
	for s in range(0, _p.size(), maxi(1, _p.size() / 4000)):
		var c := Vector3i((_p[s] / CELL).floor()); var b := 0.03
		for x in range(-1, 2): for y in range(-1, 2): for z in range(-1, 2):
			for q: Vector3 in g.get(c + Vector3i(x, y, z), PackedVector3Array()): b = minf(b, q.distance_to(_p[s]))
		d.append(b)
	d.sort()
	return "gap half %.4f, 95%% %.4f, 99%% %.4f" % [d[d.size() / 2], d[int(d.size() * 0.95)], d[int(d.size() * 0.99)]]

static func _tone(c: Vector3) -> Vector3: return Vector3(sqrt(c.x), sqrt(c.y), sqrt(c.z))

static func _img(t: Texture2D) -> Image:
	var i := t.get_image()
	if i.is_compressed(): i.decompress()
	return i

## as the graphics card reads it there: between the four texels
func _at(i: Image, t: Vector2) -> Color:
	var q := Vector2(fposmod(t.x, 1.0) * i.get_width() - 0.5, fposmod(t.y, 1.0) * i.get_height() - 0.5); var b := q.floor(); var f := q - b
	var g := func(x: int, y: int) -> Color: return i.get_pixel(posmod(int(b.x) + x, i.get_width()), posmod(int(b.y) + y, i.get_height()))
	return (g.call(0, 0) as Color).lerp(g.call(1, 0), f.x).lerp((g.call(0, 1) as Color).lerp(g.call(1, 1), f.x), f.y)

func _mean(q: Vector3, face: Vector3, side: float) -> Vector3:
	var c := Vector3i((q / CELL).floor()); var sum := Vector3.ZERO
	for x in range(-1, 2): for y in range(-1, 2): for z in range(-1, 2):
		for i: int in _grid.get(c + Vector3i(x, y, z), PackedInt32Array()):
			if _n[i].dot(face) > side: sum += _n[i] / maxf(0.0001, q.distance_squared_to(_p[i]))
	return sum.normalized() if sum.length() > 0.001 else face

func _near(q: Vector3, face: Vector3) -> int:
	var c := Vector3i((q / CELL).floor()); var best := INF; var to := -1
	for reach in [1, 3]:
		for x in range(-reach, reach + 1): for y in range(-reach, reach + 1): for z in range(-reach, reach + 1):
			for i: int in _grid.get(c + Vector3i(x, y, z), PackedInt32Array()):
				var d := q.distance_squared_to(_p[i])
				if d < best and _n[i].dot(face) > 0.3: best = d; to = i
		if to >= 0: return to
	return to
