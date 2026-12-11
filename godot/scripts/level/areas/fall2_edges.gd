extends Node
## debug: `--fall2-edges=x0,x1,z0,z1,y` prints, for every whole z in the box, the x runs of floor at height y (+-0.6)
## at 0.1 m steps, and for every whole x the z runs.
var spec := ""
func _runs(ss, fixed: float, a: float, b: float, y: float, along_x: bool) -> String:
	var out := ""; var inrun := false; var s := 0.0
	var t := a
	while t <= b + 0.001:
		var p := Vector3(t, 14, fixed) if along_x else Vector3(fixed, 14, t)
		var q := PhysicsRayQueryParameters3D.create(p, p + Vector3(0, -16, 0)); q.collision_mask = 1
		var h = ss.intersect_ray(q)
		var on: bool = not h.is_empty() and absf(h.position.y - y) < 0.6
		if on and not inrun: inrun = true; s = t
		if not on and inrun: inrun = false; out += " [%.1f..%.1f]" % [s, t - 0.1]
		t += 0.1
	if inrun: out += " [%.1f..%.1f]" % [s, b]
	return out
func _ready() -> void:
	if not await preload("res://scripts/level/flake265/flake265.gd").wait(self, 8.0): return
	var v := spec.split_floats(",")
	var ss: PhysicsDirectSpaceState3D = get_parent().get_world_3d().direct_space_state
	for z in range(int(v[2]), int(v[3]) + 1, 2): print("z %d x:%s" % [z, _runs(ss, z + 0.05, v[0], v[1], v[4], true)])
	for x in range(int(v[0]), int(v[1]) + 1, 2): print("x %d z:%s" % [x, _runs(ss, x + 0.05, v[2], v[3], v[4], false)])
	get_tree().quit()
