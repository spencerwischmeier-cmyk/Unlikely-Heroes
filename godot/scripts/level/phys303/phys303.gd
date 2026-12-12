extends RefCounted
## phys303: physics-tick cost. The engine side is small (Jolt step 0.2-0.3 ms a tick, no Area3D in level 1, no static
## body moves, 21-46 space queries a tick costing 0.15-0.23 ms); the physics tick is mostly script callbacks.
## The fixes here skip work whose result nobody can see or use. `--no-phys303` turns them off.
static var ON := not OS.get_cmdline_user_args().has("--no-phys303")
## `--phys303-check`: every skipped test is also run the old way and a different answer counted (printed at exit by
## the logger): checks / misses.
static var CHECK := OS.get_cmdline_user_args().has("--phys303-check")
static var checks := 0
static var misses := 0

## Squared distance past which nothing under `n` is drawn (its meshes' visibility_range_end, +3 m for the AABB
## centre); INF when any mesh has no end. Re-read every ~5 s (pc126 / pop222 widen ranges after the build).
static func draw_r2(n: Node3D, e: Dictionary) -> float:
	var f := Engine.get_physics_frames()
	if e.has("p303_r2") and f - int(e.get("p303_f", 0)) < 600: return e.p303_r2
	var r := 0.0
	var all: Array = n.find_children("*", "GeometryInstance3D", true, false)
	if n is GeometryInstance3D: all.append(n)
	for g in all:
		var end: float = (g as GeometryInstance3D).visibility_range_end
		if end <= 0.0: r = INF; break
		r = maxf(r, end + 3.0)
	if all.is_empty(): r = INF
	e.p303_r2 = r * r if r != INF else INF
	e.p303_f = f
	return e.p303_r2

