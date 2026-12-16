extends RefCounted
## env451 shared area helpers: pennants and anemometers on brackets just outside the rims (the pole stands off the deck,
## never on it), and steam plumes rising past the rims from under the lip.
const K5 := preload("res://scripts/level/env451/env451_kit.gd")
const A4 := preload("res://scripts/level/env402/env402_air.gd")
const COLS := [Color(0.86, 0.26, 0.2), Color(0.98, 0.74, 0.2), Color(0.2, 0.58, 0.62), Color(0.95, 0.93, 0.86), Color(0.36, 0.42, 0.7)]
const DROP := 1.15     # rim face bottom under the deck top

## `drop`: spots (x, z) left out after the pick (within 1.5 m), so the others keep their places
static func pennants(L, B, host: Node3D, names: Array, spacing: float, max_n: int, seed_ := 0, avoid: Array = [], drop: Array = []) -> Array:
	var pts: Array = []
	var i := seed_
	for s in K5.rim_spots(L, names, spacing, max_n, 5.0, avoid):
		var p: Vector3 = (s[0] as Vector3) + (s[1] as Vector3) * 0.24
		if drop.any(func(d): return Vector2(p.x, p.z).distance_to(d) < 1.5): i += 1; continue
		K5.pennant(B, host, p, DROP + 2.5, COLS[i % COLS.size()])
		pts.append(p); i += 1
	return pts

static func anemometers(L, B, host: Node3D, names: Array, max_n: int, avoid: Array = []) -> Array:
	var pts: Array = []
	for s in K5.rim_spots(L, names, 12.0, max_n, 5.0, avoid):
		var p: Vector3 = (s[0] as Vector3) + (s[1] as Vector3) * 0.24
		K5.anemometer(B, host, p, DROP + 1.9)
		pts.append(p)
	return pts

static func plumes(L, host: Node3D, names: Array, gap: float, max_n: int, base_i: int, avoid: Array = []) -> Array:
	var pts: Array = []
	for s in K5.rim_spots(L, names, gap, max_n, 4.0, avoid, 2.0):
		var p: Vector3 = (s[0] as Vector3) + (s[1] as Vector3) * 1.2 + Vector3.UP * 0.3
		var e: CPUParticles3D = A4.plume(p, base_i + pts.size(), s[1])
		e.name = "E451_near_plume_%d" % (base_i + pts.size())
		host.add_child(e)
		pts.append(p)
	return pts

static func log_pts(tag: String, pts: Array) -> void:
	if OS.get_cmdline_user_args().has("--env451-log"):
		for p in pts: print("[env451] ", tag, " at ", (p as Vector3).snapped(Vector3.ONE * 0.1))
