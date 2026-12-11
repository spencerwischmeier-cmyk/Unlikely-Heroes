extends Node
## walk162 dev audit (`--walk162-audit=x,z,r;x,z,r`): lists the visible flat upward faces (normal.y > 0.95, 0.12 m2 and up) within r metres of each
## point that have no collider at their height (a ray from 0.35 m above to 0.25 m below finds nothing on layer 1), binned on a 1 m grid:
## cell, height, how many faces, the mesh. These are the surfaces that look standable and are not.
var spec := ""
func _ready() -> void: _run.call_deferred()
func _run() -> void:
	while Game.level == null or Game.player == null:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	for i in 300:
		if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var L: Node = Game.level
	var sp: PhysicsDirectSpaceState3D = L.get_world_3d().direct_space_state
	for s in spec.split(";"):
		var v := s.split_floats(",")
		if v.size() < 3: continue
		var c := Vector3(v[0], 0, v[1]); var r := v[2]
		print("[audit] ==== ", c, " r ", r)
		var bins := {}
		for n in L.find_children("*", "MeshInstance3D", true, false):
			var m := n as MeshInstance3D
			if m.mesh == null or not m.is_visible_in_tree() or m.skin != null: continue
			var pth := String(L.get_path_to(m))
			if pth.begins_with("WorldBeyond") or pth.begins_with("SkyWorld") or pth.contains("Label3D") or pth.contains("L47_cables"): continue
			var bb := m.global_transform * m.get_aabb()
			if Vector2(clampf(c.x, bb.position.x, bb.end.x) - c.x, clampf(c.z, bb.position.z, bb.end.z) - c.z).length() > r: continue
			if bb.size.x > 150.0: continue
			var f: PackedVector3Array = m.mesh.get_faces()
			if f.size() > 90000: continue
			var xf := m.global_transform
			for i in range(0, f.size(), 3):
				var p0 := xf * f[i]; var p1 := xf * f[i + 1]; var p2 := xf * f[i + 2]
				var nr := (p1 - p0).cross(p2 - p0)
				var ar := nr.length() * 0.5
				if ar < 0.06 or nr.normalized().y < 0.95: continue
				var ct := (p0 + p1 + p2) / 3.0
				if Vector2(ct.x - c.x, ct.z - c.z).length() > r: continue
				var q := PhysicsRayQueryParameters3D.create(ct + Vector3.UP * 0.35, ct + Vector3.DOWN * 0.25); q.collision_mask = 1
				if not sp.intersect_ray(q).is_empty(): continue
				var k := "%d,%d,%.1f" % [floori(ct.x), floori(ct.z), snappedf(ct.y, 0.2)]
				var e: Dictionary = bins.get_or_add(k, {n = 0, a = 0.0, m = pth})
				e.n += 1; e.a += ar
		var keys := bins.keys(); keys.sort()
		for k in keys:
			var e: Dictionary = bins[k]
			if e.a >= 0.3: print("[audit] cell ", k, " area ", snappedf(e.a, 0.1), " ", String(e.m).right(60))
	get_tree().quit()
