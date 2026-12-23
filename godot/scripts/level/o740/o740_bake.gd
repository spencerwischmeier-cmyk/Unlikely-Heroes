extends SceneTree
## Makes o740_ship.res, traffic.gd's shuttle for atmos500's far ships (the model's own simpler versions stop at 10,327 triangles, because its
## texture is cut into many small islands): `godot --headless --path . -s res://scripts/level/o740/o740_bake.gd`. Corners at one place are
## joined and the shell is simplified. What is left is unwrapped anew and gets a small texture of its own, each spot of it taken from the
## nearest spot of the full model. One colour a face was tried first: at 60 pixels the windows and stripes were gone.
const FACES := 2000
const TEX := 512
const CELL := 0.03             # the model is 1.9 long
var _pts := PackedVector3Array(); var _nor := PackedVector3Array(); var _col := PackedColorArray(); var _grid := {}

func _init() -> void:
	var n: Node = load("res://models/panic/shuttle.glb").instantiate(); var m: Mesh = null; var bv := 0.0
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):      # the biggest one, as atmos500 picks it
		if mi.mesh.get_aabb().get_volume() > bv: bv = mi.mesh.get_aabb().get_volume(); m = mi.mesh
	var a := m.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]; var no: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var src := m.surface_get_material(0) as StandardMaterial3D
	var img := src.albedo_texture.get_image(); if img.is_compressed(): img.decompress()
	var orm := src.roughness_texture.get_image(); if orm.is_compressed(): orm.decompress()
	# the full model as points with a colour, a normal
	var hull := Vector2.ZERO
	for g in range(0, ix.size(), 3):
		var x := ix[g]; var y := ix[g + 1]; var z := ix[g + 2]
		var k := clampi(ceili(maxf(v[x].distance_to(v[y]), maxf(v[y].distance_to(v[z]), v[x].distance_to(v[z]))) / 0.006), 1, 60)
		for i in k: for j in k - i:
			var w := Vector3(i + 1.0 / 3.0, j + 1.0 / 3.0, 0) / k; w.z = 1.0 - w.x - w.y
			var t := uv[x] * w.x + uv[y] * w.y + uv[z] * w.z; var p := v[x] * w.x + v[y] * w.y + v[z] * w.z; var o := _at(orm, t); hull += Vector2(o.g, o.b)
			var c := Vector3i((p / CELL).floor())
			if not _grid.has(c): _grid[c] = PackedInt32Array()
			_grid[c].append(_pts.size()); _pts.append(p); _nor.append((no[x] * w.x + no[y] * w.y + no[z] * w.z).normalized()); _col.append(_at(img, t))
	hull /= _pts.size()
	var at := {}; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var idx := PackedInt32Array()
	for i in ix:
		var k := v[i].snapped(Vector3.ONE * 0.0001)
		if not at.has(k): at[k] = at.size(); st.add_vertex(v[i])
		idx.append(at[k])
	for f in range(0, idx.size(), 3): if idx[f] != idx[f + 1] and idx[f + 1] != idx[f + 2] and idx[f] != idx[f + 2]: for k in 3: st.add_index(idx[f + k])
	st.generate_normals()
	var few := st.generate_lod(1.0, FACES * 3); var b := st.commit_to_arrays(); b[Mesh.ARRAY_INDEX] = few
	var one := ArrayMesh.new(); one.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b)
	one.lightmap_unwrap(Transform3D.IDENTITY, 1.9 * 3.0 / TEX)
	b = one.surface_get_arrays(0); var bp: PackedVector3Array = b[Mesh.ARRAY_VERTEX]; var bn: PackedVector3Array = b[Mesh.ARRAY_NORMAL]; var bu: PackedVector2Array = b[Mesh.ARRAY_TEX_UV2]; few = b[Mesh.ARRAY_INDEX]
	var pic := Image.create(TEX, TEX, false, Image.FORMAT_RGBA8); var used := 0
	for f in range(0, few.size(), 3):
		var u := bu[few[f]] * TEX; var q := bu[few[f + 1]] * TEX; var r := bu[few[f + 2]] * TEX; var den := (q - u).cross(r - u)
		if absf(den) < 1e-6: continue
		var face := (bp[few[f + 2]] - bp[few[f]]).cross(bp[few[f + 1]] - bp[few[f]]).normalized()
		var lo := u.min(q).min(r).floor(); var hi := u.max(q).max(r).ceil()
		for py in range(maxi(0, int(lo.y)), mini(TEX, int(hi.y))): for px in range(maxi(0, int(lo.x)), mini(TEX, int(hi.x))):
			var s := Vector2(px + 0.5, py + 0.5); var w1 := (s - u).cross(r - u) / den; var w2 := (q - u).cross(s - u) / den
			if w1 < -0.001 or w2 < -0.001 or w1 + w2 > 1.001: continue
			var i := _near(bp[few[f]] * (1.0 - w1 - w2) + bp[few[f + 1]] * w1 + bp[few[f + 2]] * w2, face)
			if i >= 0: pic.set_pixel(px, py, _col[i]); used += 1
	for i in bn.size():
		bn[i] = _mean(bp[i], bn[i])
	for pass_ in 8:      # colour runs out past the edges of each part, so the smaller versions of the texture have no dark seams
		var was: Image = pic.duplicate()
		for y in TEX: for x in TEX:
			if was.get_pixel(x, y).a > 0.0: continue
			var sum := Color(0, 0, 0, 0); var k := 0
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var e := Vector2i(x, y) + d
				if e.x >= 0 and e.y >= 0 and e.x < TEX and e.y < TEX and was.get_pixelv(e).a > 0.0: sum += was.get_pixelv(e); k += 1
			if k > 0: pic.set_pixel(x, y, sum / k)
	pic.convert(Image.FORMAT_RGB8); pic.save_png("/tmp/o740_ship.png"); pic.generate_mipmaps(); pic.compress(Image.COMPRESS_S3TC, Image.COMPRESS_SOURCE_SRGB)
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = bp; arr[Mesh.ARRAY_NORMAL] = bn; arr[Mesh.ARRAY_TEX_UV] = bu; arr[Mesh.ARRAY_INDEX] = few
	var mesh := ArrayMesh.new(); mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := StandardMaterial3D.new(); mat.albedo_texture = ImageTexture.create_from_image(pic); mat.albedo_color = src.albedo_color; mat.roughness = hull.x; mat.metallic = hull.y      # (the texture's green and blue, over the hull)
	mesh.surface_set_material(0, mat)
	ResourceSaver.save(mesh, "res://scripts/level/o740/o740_ship.res", ResourceSaver.FLAG_COMPRESS)
	print("[o740] far ship: rough %.2f metal %.2f, %d faces of %d, %d points, %d spots, box %s for %s" % [mat.roughness, mat.metallic, few.size() / 3, ix.size() / 3, _pts.size(), used, mesh.get_aabb().size, m.get_aabb().size]); n.free(); quit()

func _at(i: Image, t: Vector2) -> Color:
	return i.get_pixel(mini(int(fposmod(t.x, 1.0) * i.get_width()), i.get_width() - 1), mini(int(fposmod(t.y, 1.0) * i.get_height()), i.get_height() - 1))

## the full model's normal round here, over the faces that look the same way
func _mean(q: Vector3, face: Vector3) -> Vector3:
	var c := Vector3i((q / CELL).floor()); var sum := Vector3.ZERO
	for x in range(-1, 2): for y in range(-1, 2): for z in range(-1, 2):
		for i: int in _grid.get(c + Vector3i(x, y, z), PackedInt32Array()): if _nor[i].dot(face) > 0.6: sum += _nor[i]
	return sum.normalized() if sum.length() > 0.001 else face

## the nearest point of the full model that faces the same way
func _near(q: Vector3, face: Vector3) -> int:
	var c := Vector3i((q / CELL).floor()); var best := INF; var to := -1
	for reach in [1, 3]:
		for x in range(-reach, reach + 1): for y in range(-reach, reach + 1): for z in range(-reach, reach + 1):
			var l = _grid.get(c + Vector3i(x, y, z))
			if l == null: continue
			for i: int in l:
				var d := q.distance_squared_to(_pts[i])
				if d < best and _nor[i].dot(face) > 0.3: best = d; to = i
		if to >= 0: return to
	return to
