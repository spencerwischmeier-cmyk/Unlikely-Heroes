extends RefCounted
## i825 (level 1, PC tier): an enemy's shot that flies through a prop without a collider (cases, cones, baskets, jars, stools, sacks,
## lamps ...) moves it, as his own shots do. i798 did that only for the prop a shot ends on. `--no-i825` = off (so does `--no-i798`).
## Report: /mnt/project-files/manager/i825/report.md. Looks only: the shot flies on, and its hits, cover and damage stay as they were.
## An enemy's shot flies straight, so what it will cross is worked out once, when it is first seen, and then only waited for.
const I798 := preload("res://scripts/level/i798/i798.gd")
static var OFF: bool = OS.get_cmdline_user_args().has("--no-i825")
static func on() -> bool: return not OFF and I798.on()

## one step of a shot `s` (combat.gd's) that hit nothing. r = i656.gd
static func fly(r: Node, s: Dictionary, dt: float) -> void:
	if not s.has("i825"): s.i825 = _plan(r, s, dt); s.i825_t = 0.0
	s.i825_t += dt
	var todo: Array = s.i825
	while not todo.is_empty() and float(todo[-1][0]) <= float(s.i825_t):
		var c: Array = todo.pop_back(); r._answer(c[1], s.vel, I798.ENEMY, c[2])
		var v := (s.vel as Vector3).normalized()       # i881: and throws its own chips, once a third of a second (load: the two files need each other)
		load("res://scripts/level/i881/i881.gd").through(r, c[1], c[2] - v * 0.3, c[2] + v * (float(c[1].rad) * 2.0 + 0.3), false)

## what is on its way: [seconds from now, the thing, where it is hit], the first one last. Ropes and cables are left out, and so is what the
## shooter stands in
static func _plan(r: Node, s: Dictionary, dt: float) -> Array:
	var out := []; var vel: Vector3 = s.vel; var a: Vector3 = (s.node as Node3D).global_position - vel * dt; var b := a + vel * (float(s.life) + dt)      # (it has just moved)
	for e in r.near:
		if e.has("line"): continue
		var rad: float = e.rad
		if Geometry3D.get_closest_point_to_segment(e.at, a, b).distance_squared_to(e.at) > rad * rad: continue
		var p: Vector3 = (e.inv as Transform3D) * a; var q: Vector3 = (e.inv as Transform3D) * b; var at := INF
		for bx: AABB in e.boxes:
			if bx.has_point(p): at = INF; break
			var x: Variant = bx.intersects_segment(p, q)
			if x != null: at = minf(at, p.distance_to(x) / p.distance_to(q))
		if at < INF: out.append([at * (float(s.life) + dt), e, a.lerp(b, at)])
	out.sort_custom(func(x, y): return x[0] > y[0])
	return out
