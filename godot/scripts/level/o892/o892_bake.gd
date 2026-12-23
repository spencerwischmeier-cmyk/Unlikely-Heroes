extends SceneTree
## Makes o892_tower.res, a light model of docks/sky_tower.glb for the districts far off (the model's own texture lies in many small islands, so
## the engine's simplifier finds no far version of it): `godot --headless --path . -s res://scripts/level/o892/o892_bake.gd [-- --faces=2200]`.
## Works like o740_bake.gd: corners at one place are joined, the shell is simplified and unwrapped anew. Every spot of its textures is taken from
## the full model in front of it: colour, roughness and metal, and the way the full model faces there (its shape and its normal map).
const TEX := 1024
const REACH := 0.03            # the model is 1.9 tall
const TIP := 0.63
const AXIS := Vector2(0.1865, 0.2145)      # the spire's
var FACES := 2200

func _init() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--faces="): FACES = int(a.get_slice("=", 1))
	var n: Node = load("res://models/docks/sky_tower.glb").instantiate(); var m: Mesh = (n.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	var a := m.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]; var no: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var sa: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var src := m.surface_get_material(0) as StandardMaterial3D
	var img := _image(src.albedo_texture); var orm := _image(src.roughness_texture); var nm := _image(src.normal_texture)
	var full := TriangleMesh.new(); var flat := PackedVector3Array()
	for i in ix: flat.append(v[i])
	full.create_from_faces(flat)
	var at := {}; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var idx := PackedInt32Array()
	for i in ix:
		var k := v[i].snapped(Vector3.ONE * 0.0001)
		if not at.has(k): at[k] = at.size(); st.add_vertex(v[i])
		idx.append(at[k])
	var tip := PackedVector3Array()      # the spire's thin top stays as it is: the simplifier takes it off, and w691's flags hang there
	for f in range(0, idx.size(), 3):
		if idx[f] == idx[f + 1] or idx[f + 1] == idx[f + 2] or idx[f] == idx[f + 2]: continue
		var top := minf(v[ix[f]].y, minf(v[ix[f + 1]].y, v[ix[f + 2]].y)) > TIP
		for k in 3:
			if top: tip.append(v[ix[f + k]])
			else: st.add_index(idx[f + k])
	st.generate_normals()
	var few := st.generate_lod(1.0, FACES * 3); var arr := st.commit_to_arrays()
	var va: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var na: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]; var place := {}
	for q in tip:      # its corners as they were
		if not place.has(q): place[q] = va.size(); va.append(q); na.append(Vector3(q.x - AXIS.x, 0.0, q.z - AXIS.y).normalized())
		few.append(place[q])
	arr[Mesh.ARRAY_VERTEX] = va; arr[Mesh.ARRAY_NORMAL] = na
	arr[Mesh.ARRAY_INDEX] = few
	var one := ArrayMesh.new(); one.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	one.lightmap_unwrap(Transform3D.IDENTITY, 1.9 * 2.4 / TEX)
	arr = one.surface_get_arrays(0); var bp: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]; var bnr: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]; few = arr[Mesh.ARRAY_INDEX]
	bnr.fill(Vector3.ZERO)      # normals by part, so an edge between two parts stays sharp
	for f in range(0, few.size(), 3):
		var c := (bp[few[f + 2]] - bp[few[f]]).cross(bp[few[f + 1]] - bp[few[f]])
		for k in 3: bnr[few[f + k]] += c
	for i in bnr.size(): bnr[i] = bnr[i].normalized() if bnr[i].length() > 0.0 else Vector3.UP
	var re := []; re.resize(Mesh.ARRAY_MAX); re[Mesh.ARRAY_VERTEX] = bp; re[Mesh.ARRAY_NORMAL] = bnr; re[Mesh.ARRAY_TEX_UV] = arr[Mesh.ARRAY_TEX_UV2]; re[Mesh.ARRAY_INDEX] = few
	st = SurfaceTool.new(); st.create_from_arrays(re); st.generate_tangents(); arr = st.commit_to_arrays()
	bp = arr[Mesh.ARRAY_VERTEX]; bnr = arr[Mesh.ARRAY_NORMAL]; few = arr[Mesh.ARRAY_INDEX]; var ta: PackedFloat32Array = arr[Mesh.ARRAY_TANGENT]; var bu: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var pics: Array[Image] = []; var used := 0; var missed := 0
	for i in 3: pics.append(Image.create(TEX, TEX, false, Image.FORMAT_RGBA8))
	for f in range(0, few.size(), 3):
		var x := few[f]; var y := few[f + 1]; var z := few[f + 2]; var u := bu[x] * TEX; var q := bu[y] * TEX; var r := bu[z] * TEX; var den := (q - u).cross(r - u)
		if absf(den) < 1e-6: continue
		var face := (bp[z] - bp[x]).cross(bp[y] - bp[x]).normalized(); var lo := u.min(q).min(r).floor(); var hi := u.max(q).max(r).ceil()
		for py in range(maxi(0, int(lo.y)), mini(TEX, int(hi.y))): for px in range(maxi(0, int(lo.x)), mini(TEX, int(hi.x))):
			var s := Vector2(px + 0.5, py + 0.5); var w1 := (s - u).cross(r - u) / den; var w2 := (q - u).cross(s - u) / den; var w0 := 1.0 - w1 - w2
			if w1 < -0.001 or w2 < -0.001 or w0 < -0.001: continue
			# the full model straight in front or behind, the nearest face of it that looks the same way
			var p := bp[x] * w0 + bp[y] * w1 + bp[z] * w2; var from := p + face * REACH; var hit := {}
			for k in 8:
				var c := full.intersect_ray(from, -face)
				if c.is_empty() or (p - c.position as Vector3).dot(face) > REACH: break
				if _facing(c.face_index * 3, flat).dot(face) > 0.25 and (hit.is_empty() or p.distance_to(c.position) < p.distance_to(hit.position)): hit = c
				from = c.position - face * 0.0002
			if hit.is_empty(): missed += 1; continue
			var g: int = hit.face_index * 3; var c := Geometry3D.get_triangle_barycentric_coords(hit.position, flat[g], flat[g + 1], flat[g + 2]); var a0 := ix[g]; var a1 := ix[g + 1]; var a2 := ix[g + 2]
			var t := uv[a0] * c.x + uv[a1] * c.y + uv[a2] * c.z; var so := (no[a0] * c.x + no[a1] * c.y + no[a2] * c.z).normalized();
			var stn := (_tan(sa, a0) * c.x + _tan(sa, a1) * c.y + _tan(sa, a2) * c.z).normalized(); var sbn := so.cross(stn) * sa[a0 * 4 + 3]
			var e := _at(nm, t); var d := Vector2(e.r * 2.0 - 1.0, e.g * 2.0 - 1.0) * src.normal_scale; var h := (stn * d.x + sbn * d.y + so * sqrt(maxf(0.0, 1.0 - d.length_squared()))).normalized()
			var o := (bnr[x] * w0 + bnr[y] * w1 + bnr[z] * w2).normalized(); var tn := _tan(ta, x) * w0 + _tan(ta, y) * w1 + _tan(ta, z) * w2; tn = (tn - o * tn.dot(o)).normalized(); var bn := o.cross(tn) * ta[x * 4 + 3]
			var l := Vector3(h.dot(tn), h.dot(bn), maxf(h.dot(o), 0.15)).normalized(); var rm := _at(orm, t)
			pics[0].set_pixel(px, py, _at(img, t)); pics[1].set_pixel(px, py, Color(1.0, rm.g, rm.b)); pics[2].set_pixel(px, py, Color(l.x * 0.5 + 0.5, l.y * 0.5 + 0.5, l.z * 0.5 + 0.5)); used += 1
	_spread(pics)
	var tex: Array[ImageTexture] = []
	for i in 3:
		pics[i].convert(Image.FORMAT_RGB8); pics[i].save_png("/tmp/o892_%d.png" % i); pics[i].generate_mipmaps(i == 2)
		if i < 2: pics[i].compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_SRGB if i == 0 else Image.COMPRESS_SOURCE_GENERIC)
		else: pics[i].compress_from_channels(Image.COMPRESS_S3TC, Image.USED_CHANNELS_RG)
		tex.append(ImageTexture.create_from_image(pics[i]))
	var mesh := ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := src.duplicate() as StandardMaterial3D; mat.albedo_texture = tex[0]; mat.roughness_texture = tex[1]; mat.metallic_texture = tex[1]; mat.normal_texture = tex[2]; mat.normal_scale = 1.0
	if mat.ao_enabled: mat.ao_texture = tex[1]
	mesh.surface_set_material(0, mat)
	ResourceSaver.save(mesh, "res://scripts/level/o892/o892_tower.res", ResourceSaver.FLAG_COMPRESS)
	print("[o892] light tower: %d faces of %d, %d corners, %d spots (%d more found nothing), box %s for %s, formats %s" % [few.size() / 3, ix.size() / 3, bp.size(), used, missed, mesh.get_aabb().size, m.get_aabb().size, pics.map(func(p): return p.get_format())])
	n.free(); quit()

func _image(t: Texture2D) -> Image:
	var i := t.get_image()
	if i.is_compressed(): i.decompress()
	return i

func _at(i: Image, t: Vector2) -> Color:      # smoothed between its spots, as the picture card does it
	var w := i.get_width(); var h := i.get_height(); var q := Vector2(t.x * w - 0.5, t.y * h - 0.5); var x := floori(q.x); var y := floori(q.y); var f := q - Vector2(x, y)
	return i.get_pixel(posmod(x, w), posmod(y, h)).lerp(i.get_pixel(posmod(x + 1, w), posmod(y, h)), f.x).lerp(i.get_pixel(posmod(x, w), posmod(y + 1, h)).lerp(i.get_pixel(posmod(x + 1, w), posmod(y + 1, h)), f.x), f.y)

func _facing(g: int, v: PackedVector3Array) -> Vector3: return (v[g + 2] - v[g]).cross(v[g + 1] - v[g]).normalized()

func _tan(t: PackedFloat32Array, i: int) -> Vector3: return Vector3(t[i * 4], t[i * 4 + 1], t[i * 4 + 2])

## colours run out past the edges of each part, so the smaller versions of the textures have no dark seams
func _spread(pics: Array[Image]) -> void:
	var full := PackedByteArray(); full.resize(TEX * TEX); var edge := PackedInt32Array()
	for y in TEX: for x in TEX: if pics[0].get_pixel(x, y).a > 0.0: full[y * TEX + x] = 1; edge.append(y * TEX + x)
	while not edge.is_empty():      # outwards from the filled spots, ring by ring, until the whole sheet is full
		var next := PackedInt32Array()
		for e in edge:
			var x := e % TEX; var y := e / TEX
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx := x + d.x; var ny := y + d.y
				if nx < 0 or ny < 0 or nx >= TEX or ny >= TEX or full[ny * TEX + nx] == 1: continue
				full[ny * TEX + nx] = 1; next.append(ny * TEX + nx)
				for p in pics: p.set_pixel(nx, ny, p.get_pixel(x, y))
		edge = next
