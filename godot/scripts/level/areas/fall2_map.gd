extends Node
## debug: `--fall2-map=x0,x1,z0,z1` prints an ASCII floor map (1 m cells, ray down from y 14): '.' void, digits = floor height (int),
## '|' = a rail/guard (hit above floor+0.8 by a ray at y 14 ... shown as 'R' when the top hit is 0.6..1.6 m above the ground floor).
var spec := ""
func _ready() -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 8.0): return
	var v := spec.split_floats(",")
	for c in get_parent().checkpoints:
		if Vector2(c.pos.x - (v[0] + v[1]) / 2, c.pos.z - (v[2] + v[3]) / 2).length() < 25: print("[fall2] cp ", c)
	var ss: PhysicsDirectSpaceState3D = get_parent().get_world_3d().direct_space_state
	for z in range(int(v[2]), int(v[3])):
		var row := "%4d " % z
		for x in range(int(v[0]), int(v[1])):
			var q := PhysicsRayQueryParameters3D.create(Vector3(x + 0.5, 14, z + 0.5), Vector3(x + 0.5, -2, z + 0.5))
			q.collision_mask = 1
			var h := ss.intersect_ray(q)
			if h.is_empty(): row += "."; continue
			var y: float = h.position.y
			var q2 := PhysicsRayQueryParameters3D.create(Vector3(x + 0.5, 14, z + 0.5), Vector3(x + 0.5, -2, z + 0.5))
			q2.collision_mask = 0xFFFFF
			var h2 := ss.intersect_ray(q2)
			if not h2.is_empty() and h2.position.y - y > 0.5 and h2.position.y - y < 1.8: row += "R"
			else: row += str(clampi(int(y), 0, 9))
		print(row)
	print("x from ", v[0], " to ", v[1] - 1)
	get_tree().quit()
