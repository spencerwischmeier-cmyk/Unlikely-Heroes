extends RefCounted
## env402 yard: steam breathing up past the Crane Yard's deck edges. The free stretches of rim (nothing attached within
## 1.6 m out: env361_walls.edge_faces, the same scan env361 hung its floodlights on) of Container Row and the holding pen
## give plumes at least 16 m apart, 7 at most. A plume starts under the lip 1.2 m out (from the
## vents env361 dressed the rim with) as a thin column of wisps that fades as it climbs past the rail and leans out
## with the wind (never back over the floor); it is woken by env402_air.gd while Vesk is within ~70 m.
## The gate island (the way in, and the big sign frame on its north rim), the arena (a fight floor) and the foundry (its own
## stacks) are left out. `--no-env402-yard` = off.
const Walls := preload("res://scripts/level/env361/env361_walls.gd")
const Air := preload("res://scripts/level/env402/env402_air.gd")
const NAMES := ["yard_row", "yard_pen"]
const MAX := 7
const GAP := 16.0

static func build(L, B, host: Node3D) -> void:
	var faces: Array = Walls.edge_faces(L, NAMES, 4.0)
	faces.sort_custom(func(a, b): return a[2] > b[2])
	var pts: Array = []
	for f in faces:
		var p: Vector3 = f[0] + (f[1] as Vector3) * 1.2 + Vector3.UP * 0.3   # outside the rail line, under the lip
		var ok := true
		for q in pts:
			if (q as Vector3).distance_to(p) < GAP: ok = false; break
		if not ok: continue
		pts.append(p)
		host.add_child(Air.plume(p, pts.size(), f[1]))
		if pts.size() >= MAX: break
	if OS.get_cmdline_user_args().has("--env402-log"):
		for p in pts: print("[env402] yard plume at ", (p as Vector3).snapped(Vector3.ONE * 0.1))
