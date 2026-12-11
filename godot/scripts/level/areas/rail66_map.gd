extends Node
## debug: prints an ASCII floor map (ray down from y 12) round tier 4. '.' void, '#' floor at deck height, digits other heights.
func _ready() -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 6.0): return
	var ss: PhysicsDirectSpaceState3D = get_parent().get_world_3d().direct_space_state
	var f := FileAccess.open("/tmp/claude-0/-home-user/5e25142b-515e-5151-aee2-8e6496764f06/scratchpad/rail66_map.txt", FileAccess.WRITE)
	for z in range(-36, 4, 1):
		var row := "%4d " % z
		for x in range(-100, -58, 1):
			var q := PhysicsRayQueryParameters3D.create(Vector3(x + 0.5, 14, z + 0.5), Vector3(x + 0.5, -2, z + 0.5))
			q.collision_mask = 1
			var h := ss.intersect_ray(q)
			if h.is_empty(): row += "."
			else:
				var y: float = h.position.y
				row += "#" if absf(y - 4.0) < 0.4 else (str(clampi(int(y), 0, 9)) if absf(y - 4.0) >= 0.4 else "#")
		f.store_line(row)
	f.store_line("x from -100 to -59"); f.close(); get_tree().quit()
