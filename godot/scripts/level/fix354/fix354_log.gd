extends "res://scripts/level/fly339/fly339_log.gd"
## fix354 logger (`--fix354-log`, dev only, in place of `--fly339-log`): fly339's logger, plus for each pass of a hornet or Dodger into a visible mesh a
## "[f354map]" line saying what fly339's occupancy map knew there (cell taken, blocked within the body, taken cells within 1.5 m),
## so a hole in the map shows up as `has 0`.
var _mapn := 0
func _inside(world: PhysicsDirectSpaceState3D, vis: PhysicsDirectSpaceState3D, p: Vector3, ex: Array) -> String:
	var r: String = super(world, vis, p, ex)
	var F = load("res://scripts/level/fly339/fly339.gd")
	if r.begins_with("mesh:") and F.me != null and _mapn < 4000:
		var who := "hornet"
		var d := _dodger()
		if d != null and d.global_position.distance_to(p) < 0.01: who = "dodger"
		var m = F.me
		var near := 0
		for dx in range(-2, 3):
			for dy in range(-2, 3):
				for dz in range(-2, 3):
					if m.has(m._key(p) + Vector3i(dx, dy, dz)): near += 1
		_mapn += 1
		if _mapn % 5 == 0 or who == "hornet":
			print("[f354map] %s %s %s has %d blocked %d near %d sorted %s built %s t=%.1f" % [who, r, str(p.snapped(Vector3.ONE * 0.1)), 1 if m.has(m._key(p)) else 0, 1 if m.blocked_at(p, 0.27) else 0, near, m._sorted, m.built, t])
	return r

