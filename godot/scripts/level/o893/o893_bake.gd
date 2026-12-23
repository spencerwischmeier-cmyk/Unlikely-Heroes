extends SceneTree
## Makes o893_<model>.res, the light far versions o893.gd puts into the dock robot and the truss (dev only):
## `godot --headless --path . -s res://scripts/level/o893/o893_bake.gd`, about a minute. No credits: everything comes from the models themselves.
## The import can't thin these two, because their texture is cut into thousands of small islands and it may not break one up. Here the corners at
## one place are joined first, then thinned. Each face that is left gets the one spot of the model's own texture whose colour, roughness and
## metal come closest to the average of the part it stands for, so the far version needs no texture and no material of its own.
const O893 := preload("res://scripts/level/o893/o893.gd")
const WANT := { "docks/dock_bot": [2200, 700], "docks/truss": [4200, 1400] }
const O954 := preload("res://scripts/level/o954/o954.gd")      # o954: twelve more, `-- --only=docks/island,...` bakes just those
const CELL := 0.03
const ROUND := { "docks/dock_bot": 0.9, "docks/truss": 0.8 }      # a corner's normal takes in what faces within this of its own side
const SCREEN := { "docks/dock_bot": 0.25 }      # the dark screen above this height keeps its outline: the thinning knows shapes, not colours
const FLAT := Color(0.5, 0.5, 1.0)
var _p := PackedVector3Array(); var _n := PackedVector3Array(); var _uv := PackedVector2Array(); var _grid := {}

func _init() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("--only="): only = a.get_slice("=", 1)
	for k: String in WANT.merged(O954.WANT): if only == "" or k in only.split(","): _bake(k)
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
	for faces: int in WANT.merged(O954.WANT)[k]:
		var few := st.generate_lod(1.0, faces * 3)
		var P := PackedVector3Array(); var N := PackedVector3Array(); var U := PackedVector2Array(); var T := PackedFloat32Array()
		var off := 0.0; var edge := 0.0; var faces_ := []
		for f in range(0, few.size(), 3):
			var c: Array[Vector3] = [pos[few[f]], pos[few[f + 1]], pos[few[f + 2]]]
			var face := (c[2] - c[0]).cross(c[1] - c[0]).normalized()
			if face == Vector3.ZERO: continue
			if O954.WANT.has(k): faces_.append([c, face]); continue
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
				var nn := _mean(q, face, ROUND.get(k, 0.8)); var t := nn.cross(Vector3.UP if absf(nn.y) < 0.9 else Vector3.RIGHT).normalized()
				P.append(q); N.append(nn); U.append(_uv[spots[pick]]); T.append_array([t.x, t.y, t.z, 1.0])
		if O954.WANT.has(k): off = _painted(faces_, (O954.PAINT.get(k, O954.PAINT_ELSE) as Array)[(WANT.merged(O954.WANT)[k] as Array).find(faces)], alb, orm, nrm, P, N, U, T)
		var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = P; arr[Mesh.ARRAY_NORMAL] = N; arr[Mesh.ARRAY_TEX_UV] = U; arr[Mesh.ARRAY_TANGENT] = T
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		said.append("%d faces, colour off by %.3f, edge %.3f, %s" % [P.size() / 3, off / (P.size() / 3), edge / (P.size() / 3), _gap(P)])
	out.set_meta("corners", v.size())
	ResourceSaver.save(out, O893.path(k), ResourceSaver.FLAG_COMPRESS)
	print("[o893] %s: %d faces -> %s" % [k, ix.size() / 3, "; ".join(said)]); root.free()

## o954: one colour a face loses painted stripes and seams once the faces are bigger than they are. So a face that holds two colours is cut in
## two along the straight line that parts them best, the worst faces first, until `more` faces are used up. The shape stays as it is.
func _painted(faces: Array, more: int, alb: Image, orm: Image, nrm: Image, P: PackedVector3Array, N: PackedVector3Array, U: PackedVector2Array, T: PackedFloat32Array) -> float:
	const GRID := 11
	var parts := []; var gain := PackedFloat32Array()
	for f: Array in faces:
		var c: Array[Vector3] = f[0]; var pts := []; var size := (c[2] - c[0]).cross(c[1] - c[0]).length()
		for i in GRID: for j in GRID - i:
			var w := Vector2(i + 1.0 / 3.0, j + 1.0 / 3.0) / GRID; var s := _near(c[0] * (1.0 - w.x - w.y) + c[1] * w.x + c[2] * w.y, f[1])
			if s < 0: continue
			var x := _at(alb, _uv[s]).srgb_to_linear(); pts.append([w, Vector3(x.r, x.g, x.b), s])
		if pts.is_empty(): continue
		var part := { c = c, face = f[1], n = [_mean(c[0], f[1], 0.8), _mean(c[1], f[1], 0.8), _mean(c[2], f[1], 0.8)], t = [Vector2.ZERO, Vector2(1, 0), Vector2(0, 1)], pts = pts, w = size / pts.size() }
		_line(part); parts.append(part); gain.append(part.gain)
	while more > 0 and not gain.is_empty():
		var top := Array(gain).max() as float; var at := gain.find(top)
		if top <= 0.0: break
		var p: Dictionary = parts[at]; var kids: Array = p.kids; more -= kids.size() - 1
		for i in kids.size():
			var q := { c = p.c, face = p.face, n = p.n, t = kids[i], pts = (p.pts as Array).filter(func(e: Array) -> bool: return _holds(kids[i], e[0])), w = p.w }
			if q.pts.is_empty(): q.pts = p.pts.duplicate(); q.gain = 0.0
			else: _line(q)
			if i == 0: parts[at] = q; gain[at] = q.gain
			else: parts.append(q); gain.append(q.gain)
	var off := 0.0
	for p: Dictionary in parts:
		var mean := Vector3.ZERO; var mr := Vector2.ZERO; var looks := []
		for e: Array in p.pts:
			var o := _at(orm, _uv[e[2]]); looks.append([Vector2(o.g, o.b), _at(nrm, _uv[e[2]])]); mean += e[1]; mr += looks[-1][0]
		mean /= p.pts.size(); mr /= p.pts.size()
		var best := INF; var pick := 0
		for i in looks.size():
			var b: Color = looks[i][1]; var d := _tone(p.pts[i][1]).distance_to(_tone(mean)) + 0.25 * (looks[i][0] as Vector2).distance_to(mr) + 0.3 * Vector2(b.r - FLAT.r, b.g - FLAT.g).length()
			if d < best: best = d; pick = i
		off += _tone(p.pts[pick][1]).distance_to(_tone(mean))
		for w: Vector2 in p.t:
			var u := 1.0 - w.x - w.y; var nn := ((p.n[0] as Vector3) * u + (p.n[1] as Vector3) * w.x + (p.n[2] as Vector3) * w.y).normalized()
			var t := nn.cross(Vector3.UP if absf(nn.y) < 0.9 else Vector3.RIGHT).normalized()
			P.append((p.c[0] as Vector3) * u + (p.c[1] as Vector3) * w.x + (p.c[2] as Vector3) * w.y); N.append(nn); U.append(_uv[p.pts[pick][2]]); T.append_array([t.x, t.y, t.z, 1.0])
	return off

static func _holds(t: Array, w: Vector2) -> bool:
	return (t[1] - t[0]).cross(w - t[0]) >= 0.0 and (t[2] - t[1]).cross(w - t[1]) >= 0.0 and (t[0] - t[2]).cross(w - t[2]) >= 0.0

## the straight cut through a part that leaves the least colour difference on both sides, and what it gains for each face it costs
func _line(p: Dictionary) -> void:
	p.gain = 0.0; p.kids = []; var n: int = p.pts.size()
	if n < 6: return
	var tone := PackedVector3Array(); var all := Vector3.ZERO; var sq := 0.0
	for e: Array in p.pts: var x := _tone(e[1]); tone.append(x); all += x; sq += x.length_squared()
	var whole := sq - all.length_squared() / n
	if whole / n < 0.002: return      # (one colour)
	for i in 3:
		var a: Vector2 = p.t[i]; var b: Vector2 = p.t[(i + 1) % 3]; var c: Vector2 = p.t[(i + 2) % 3]
		for x in range(1, 7): for y in range(1, 7):
			if x == 6 and y == 6 or x == 6 and y < 6 and i == 1: continue
			var m := a.lerp(b, x / 6.0); var o := a.lerp(c, y / 6.0); var d := o - m; var one := Vector3.ZERO; var k := 0
			for q in n: if d.cross((p.pts[q][0] as Vector2) - m) < 0.0: one += tone[q]; k += 1
			if k < 2 or n - k < 2: continue
			var left := sq - one.length_squared() / k - (all - one).length_squared() / (n - k)
			var kids := [[a, m, o]]
			if x == 6: kids.append([o, m, c])
			elif y == 6: kids.append([m, b, o])
			else: kids.append([m, b, c]); kids.append([m, c, o])
			var g: float = (whole - left) * float(p.w) / (kids.size() - 1)
			if g > float(p.gain): p.gain = g; p.kids = kids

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
