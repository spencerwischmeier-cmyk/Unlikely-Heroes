extends SceneTree
## Makes o632_car.res, the flying car for far away (the model's own simpler versions stop at 3,556 triangles because its texture is cut
## into many small islands): `godot --headless --path . -s res://scripts/level/o632/o632_bake.gd`. Corners at one place are joined, the
## shell is simplified, and each face left takes one spot of the texture: that of the nearest face of the full model.
const FACES := 600
func _init() -> void:
	var n: Node = load("res://models/panic/skycar.glb").instantiate(); var m: Mesh = (n.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
	var a := m.surface_get_arrays(0); var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]; var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var at := {}; var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var idx := PackedInt32Array()
	for i in ix:
		var k := v[i].snapped(Vector3.ONE * 0.0001)
		if not at.has(k): at[k] = at.size(); st.add_vertex(v[i])
		idx.append(at[k])
	for f in range(0, idx.size(), 3): if idx[f] != idx[f + 1] and idx[f + 1] != idx[f + 2] and idx[f] != idx[f + 2]: for k in 3: st.add_index(idx[f + k])
	st.generate_normals()
	var few := st.generate_lod(1.0, FACES * 3); var b := st.commit_to_arrays()
	var bv: PackedVector3Array = b[Mesh.ARRAY_VERTEX]; var bn: PackedVector3Array = b[Mesh.ARRAY_NORMAL]
	var out := SurfaceTool.new(); out.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f in range(0, few.size(), 3):
		var c := (bv[few[f]] + bv[few[f + 1]] + bv[few[f + 2]]) / 3.0; var best := INF; var spot := Vector2.ZERO
		var nf := (bv[few[f + 2]] - bv[few[f]]).cross(bv[few[f + 1]] - bv[few[f]]).normalized()
		for g in range(0, ix.size(), 3):
			var d := c.distance_squared_to((v[ix[g]] + v[ix[g + 1]] + v[ix[g + 2]]) / 3.0)
			if d < best and (v[ix[g + 2]] - v[ix[g]]).cross(v[ix[g + 1]] - v[ix[g]]).dot(nf) > 0.0: best = d; spot = (uv[ix[g]] + uv[ix[g + 1]] + uv[ix[g + 2]]) / 3.0
		for k in 3: out.set_uv(spot); out.set_normal(bn[few[f + k]]); out.add_vertex(bv[few[f + k]])
	out.index(); var mesh := out.commit(); ResourceSaver.save(mesh, "res://scripts/level/o632/o632_car.res", ResourceSaver.FLAG_COMPRESS)
	print("[o632] far car: %d faces of %d, box %s for %s" % [few.size() / 3, ix.size() / 3, mesh.get_aabb().size, m.get_aabb().size]); n.free(); quit()
