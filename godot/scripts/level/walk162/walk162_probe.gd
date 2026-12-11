extends Node
## walk162 dev probe (`--walk162-probe=x,y,z;x,y,z`): prints what is around each point: the floor under it (rays on a 1 m grid, +-3 m)
## and the meshes and colliders within 4 m. Needs --no-title --no-cutscenes --no-capture --no-bots.
var spec := ""
func _ready() -> void: _run.call_deferred()
func _run() -> void:
	while Game.level == null or Game.player == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for i in 300:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var L: Node = Game.level
	var sp: PhysicsDirectSpaceState3D = L.get_world_3d().direct_space_state
	if spec == "sign":
		for l in L.find_children("*", "Label3D", true, false):
			if (l as Label3D).text.begins_with("OFF-WORLD"):
				var lp := (l as Label3D).global_position
				print("[probe] SIGN ", String(L.get_path_to(l)), " at ", lp, " basis z ", (l as Label3D).global_transform.basis.z, " shaded ", (l as Label3D).shaded)
				for n in L.find_children("*", "Light3D", true, false):
					var lt := n as Light3D
					if lt.global_position.distance_to(lp) < 12.0: print("[probe] light ", String(L.get_path_to(lt)), " ", lt.get_class(), " at ", lt.global_position, " energy ", lt.light_energy, " shadow ", lt.shadow_enabled, " range ", lt.get("omni_range"))
				for n in L.find_children("*", "MeshInstance3D", true, false):
					var m := n as MeshInstance3D
					if m.mesh == null: continue
					var bb := m.global_transform * m.get_aabb()
					if bb.grow(0.3).has_point(lp) or (bb.get_center().distance_to(lp) < 3.0 and bb.size.length() < 3.0):
						var mat: Material = m.material_override if m.material_override else m.get_active_material(0)
						print("[probe] near ", String(L.get_path_to(m)).right(80), " c ", bb.get_center().snapped(Vector3(.01,.01,.01)), " sz ", bb.size.snapped(Vector3(.01,.01,.01)), " shadow ", m.cast_shadow, " mat ", mat.get_class() if mat else "-", " emis ", (mat as BaseMaterial3D).emission_enabled if mat is BaseMaterial3D else "-")
		get_tree().quit(); return
	for s in spec.split(";"):
		var v := s.split_floats(",")
		if v.size() < 3: continue
		var c := Vector3(v[0], v[1], v[2])
		print("[probe] ==== ", c)
		for dz in range(-3, 4):
			var row := ""
			for dx in range(-3, 4):
				var o := c + Vector3(dx, 3.0, dz)
				var q := PhysicsRayQueryParameters3D.create(o, o + Vector3.DOWN * 12.0); q.collision_mask = 1
				var h := sp.intersect_ray(q)
				row += " %5s" % ("--" if h.is_empty() else str(snappedf((h.position as Vector3).y, 0.1)))
			print("[probe] z%+d |%s" % [dz, row])
		for n in L.find_children("*", "MeshInstance3D", true, false):
			var m := n as MeshInstance3D
			if m.mesh == null or not m.is_visible_in_tree(): continue
			var bb := m.global_transform * m.get_aabb()
			if bb.grow(1.0).intersects(AABB(c - Vector3(2, 3, 2), Vector3(4, 6, 4))):
				print("[probe] mesh ", String(L.get_path_to(m)).right(70), " aabb ", bb.position.snapped(Vector3(.1,.1,.1)), bb.size.snapped(Vector3(.1,.1,.1)))
		for n in L.find_children("*", "CollisionShape3D", true, false):
			var cs := n as CollisionShape3D
			if cs.shape == null or cs.disabled: continue
			var bb2 := cs.global_transform * cs.shape.get_debug_mesh().get_aabb()
			if bb2.grow(0.5).intersects(AABB(c - Vector3(2, 3, 2), Vector3(4, 6, 4))):
				print("[probe] coll ", String(L.get_path_to(cs)).right(70), " ", cs.shape.get_class(), " aabb ", bb2.position.snapped(Vector3(.1,.1,.1)), bb2.size.snapped(Vector3(.1,.1,.1)))
	get_tree().quit()
