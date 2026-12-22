extends RefCounted
## o719 (dev): makes scripts/level/o719/tower_shade.res from models/docks/sky_tower.glb: its corner points joined by place, then the
## engine's own simplifier, first step (half the triangles; the second step lets light through the blue wall panels). Run it again if the
## model changes: `load("res://scripts/level/o719/o719_bake.gd").bake()` from a `-s` script.
const OUT := "res://scripts/level/o719/tower_shade.res"

static func bake(step := 0) -> void:
	var n: Node = (load("res://models/docks/sky_tower.glb") as PackedScene).instantiate()
	var m := simpler((n.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh, step)
	n.free()
	print("[o719] ", m.surface_get_array_index_len(0) / 3, " triangles, ", m.surface_get_array_len(0), " points, saved ", ResourceSaver.save(m, OUT, ResourceSaver.FLAG_COMPRESS))

static func simpler(me: Mesh, step: int) -> ArrayMesh:
	var a := me.surface_get_arrays(0)
	var src: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var at := {}; var vs := PackedVector3Array(); var ix := PackedInt32Array()
	for i in a[Mesh.ARRAY_INDEX]:
		var k := src[i].snapped(Vector3.ONE * 1e-5)
		if not at.has(k): at[k] = vs.size(); vs.append(src[i])
		ix.append(at[k])
	var nm := PackedVector3Array(); nm.resize(vs.size())
	for t in range(0, ix.size(), 3):
		var c := (vs[ix[t + 2]] - vs[ix[t]]).cross(vs[ix[t + 1]] - vs[ix[t]])
		for j in 3: nm[ix[t + j]] += c
	for i in nm.size(): nm[i] = nm[i].normalized()
	var b := []; b.resize(Mesh.ARRAY_MAX)
	b[Mesh.ARRAY_VERTEX] = vs; b[Mesh.ARRAY_NORMAL] = nm; b[Mesh.ARRAY_INDEX] = ix
	var im := ImporterMesh.new(); im.add_surface(Mesh.PRIMITIVE_TRIANGLES, b); im.generate_lods(180.0, 25.0, [])
	# only the points still used
	var to := {}; var v2 := PackedVector3Array(); var i2 := PackedInt32Array()
	for i in im.get_surface_lod_indices(0, step):
		if not to.has(i): to[i] = v2.size(); v2.append(vs[i])
		i2.append(to[i])
	var c2 := []; c2.resize(Mesh.ARRAY_MAX); c2[Mesh.ARRAY_VERTEX] = v2; c2[Mesh.ARRAY_INDEX] = i2
	var out := ArrayMesh.new(); out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, c2)
	return out
