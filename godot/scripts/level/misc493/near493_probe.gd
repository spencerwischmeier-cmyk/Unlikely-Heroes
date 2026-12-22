extends Node
## misc493 dev probe (`--near493=x,y,z[,r]`): after the level settles (30 s), every Node3D with geometry or a body within r m
## (default 2) of the point: path, class, world AABB, the nearest scripted ancestor, the mesh's resource, metas. Then quits.
var at := Vector3.INF
var r := 2.0
var t := 0.0
func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--near493="):
			var v := a.substr(10).split(",")
			at = Vector3(v[0].to_float(), v[1].to_float(), v[2].to_float())
			if v.size() > 3: r = v[3].to_float()
func _process(dt: float) -> void:
	t += dt
	if at == Vector3.INF or t < 30.0: return
	var st: Array = [get_tree().root]
	while not st.is_empty():
		var n: Node = st.pop_back()
		for c in n.get_children(): st.append(c)
		if not (n is Node3D): continue
		var n3 := n as Node3D
		var ab := AABB(n3.global_position, Vector3.ZERO)
		if n is VisualInstance3D: ab = n3.global_transform * (n as VisualInstance3D).get_aabb()
		elif not (n is CollisionObject3D or n is CollisionShape3D): continue
		if ab.grow(r).has_point(at) or n3.global_position.distance_to(at) < r:
			var p: Node = n; var own := ""
			while p != null:
				if p.get_script() != null: own = String(p.get_script().resource_path).get_file(); break
				p = p.get_parent()
			var res := ""
			if n is MeshInstance3D and (n as MeshInstance3D).mesh:
				var mi := n as MeshInstance3D
				var mat: Material = mi.material_override if mi.material_override else mi.mesh.surface_get_material(0)
				var mdesc := "null"
				if mat is ShaderMaterial and (mat as ShaderMaterial).shader: mdesc = String((mat as ShaderMaterial).shader.resource_path).get_file()
				elif mat is StandardMaterial3D: mdesc = "std col %s" % (mat as StandardMaterial3D).albedo_color
				res = "%s %s %s mat %s local %s rot %s scale %s" % [mi.mesh.get_class(), mi.mesh.resource_path, mi.mesh.resource_name, mdesc, mi.position, mi.rotation, mi.scale]
				if mi.mesh is TorusMesh: res += " torus %.2f/%.2f" % [(mi.mesh as TorusMesh).inner_radius, (mi.mesh as TorusMesh).outer_radius]
			if n is CollisionShape3D and (n as CollisionShape3D).shape: res = (n as CollisionShape3D).shape.get_class()
			var metas := {}
			for m in n.get_meta_list(): metas[m] = str(n.get_meta(m)).left(40)
			print("[near493] %s (%s) aabb %s..%s own %s res %s metas %s layer %s" % [n.get_path(), n.get_class(), ab.position, ab.end, own, res, metas, str(n.get("collision_layer")) if n is CollisionObject3D else "-"])
	get_tree().quit()
