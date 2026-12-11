extends Node
## debug: --fix69-map=x,z prints checkpoints within 25 m and an ASCII floor map (50x40 m) round x,z.
func _ready() -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 6.0): return
	var v: PackedFloat64Array = String(get_meta("c")).split_floats(",")
	var L = get_parent()
	for c in L.checkpoints:
		if Vector2(c.pos.x - v[0], c.pos.z - v[1]).length() < 25: print("[fix69] cp ", c)
	var ss: PhysicsDirectSpaceState3D = L.get_world_3d().direct_space_state
	for z in range(int(v[1]) - 20, int(v[1]) + 20):
		var row := "%4d " % z
		for x in range(int(v[0]) - 25, int(v[0]) + 25):
			var q := PhysicsRayQueryParameters3D.create(Vector3(x + 0.5, 16, z + 0.5), Vector3(x + 0.5, -2, z + 0.5))
			q.collision_mask = 1
			var h := ss.intersect_ray(q)
			row += "." if h.is_empty() else str(clampi(int(h.position.y), 0, 9))
		print(row)
	print("x from ", int(v[0]) - 25)
	get_tree().quit()
