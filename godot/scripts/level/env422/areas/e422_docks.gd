extends RefCounted
## env422 docks: motion and moisture for the Cargo Docks' outer piers (Pier B, Pier C, the barge and the Freight
## Gangway; Pier A is the fight floor and Pier D holds the Depot 7 bays, so neither gets anything):
##  - cloud mist welling up past the free stretches of rim (env361_walls.edge_faces: nothing attached within 1.6 m out),
##    at least 14 m apart, 6 at most;
##  - a burst standpipe on Pier B's longest free rim, spraying out over the edge into the clouds;
##  - windsocks on brackets just outside the rims (the pole stands off the deck, never on it), swinging round to the
##    shared wind and filling with its gusts.
## Emitters wake within ~60 m (env422_air.gd). No colliders, no lights. `--no-env422-docks` = off.
const Walls := preload("res://scripts/level/env361/env361_walls.gd")
const K4 := preload("res://scripts/level/env422/env422_kit.gd")
const Air := preload("res://scripts/level/env422/env422_air.gd")
const NAMES := ["pier_b", "pier_c", "pier_barge", "pier_gangway"]
const MAX_MIST := 6
const GAP := 14.0
const DEPOT := Rect2(82, 6, 40, 48)      # Pier D / Depot 7 (x, z): kept clear

static func build(L, B, host: Node3D) -> void:
	var faces: Array = Walls.edge_faces(L, NAMES, 4.0)
	faces = faces.filter(func(f): return not DEPOT.has_point(Vector2((f[0] as Vector3).x, (f[0] as Vector3).z)))
	faces.sort_custom(func(a, b): return a[2] > b[2])
	var log_on := OS.get_cmdline_user_args().has("--env422-log")
	# the standpipe: Pier B's longest free rim, at its middle, 0.5 m in from the edge
	var spray_at := Vector3.INF
	for f in faces:
		if f[3] != "pier_b": continue
		var n: Vector3 = f[1]
		var p: Vector3 = (f[0] as Vector3) + Vector3.UP * Walls.EDGE_DROP - n * 0.5
		var c := K4.standpipe(B, p, atan2(-n.z, n.x))
		for e in Air.spray(c + n * 0.14, 0, n): host.add_child(e)
		spray_at = p
		if log_on: print("[env422] docks standpipe at ", p.snapped(Vector3.ONE * 0.1), " n ", n)
		break
	# mist along the rims
	var pts: Array = []
	for f in faces:
		var n: Vector3 = f[1]
		var p: Vector3 = (f[0] as Vector3) + n * 0.9 - Vector3.UP * 0.6
		var ok := spray_at == Vector3.INF or p.distance_to(spray_at) > 5.0
		for q in pts:
			if (q as Vector3).distance_to(p) < GAP: ok = false; break
		if not ok: continue
		pts.append(p)
		host.add_child(Air.rim_mist(p, pts.size(), n, minf(float(f[2]) * 0.4, 4.0)))
		if log_on: print("[env422] docks mist at ", p.snapped(Vector3.ONE * 0.1), " ", f[3])
		if pts.size() >= MAX_MIST: break
	# windsocks: one per pier (B, C, barge), on the rim face nearest a corner of its longest free stretch
	var done := {}
	for f in faces:
		var nm: String = f[3]
		if nm == "pier_gangway" or done.has(nm): continue
		var n: Vector3 = f[1]
		var u := Vector3.UP.cross(n).normalized()
		var p: Vector3 = (f[0] as Vector3) - u * (float(f[2]) * 0.5 - 0.6) + n * 0.22   # (the other end stood in front of the cargo-lift sign)
		K4.windsock(B, host, p, 1.15 + 3.0)
		done[nm] = true
		if log_on: print("[env422] docks windsock at ", p.snapped(Vector3.ONE * 0.1), " ", nm)
