extends RefCounted
## env477 bank: the Skyharbor Savings & Loan and its vault street (the building's roof is x ~11..18, z ~37..45 at 5 m; the
## street in front is the plaza's fight floor, so nothing goes on it). A pennant flies from a bracket pole at the roof's front
## corner over the street, and the roof's vent stack breathes a soft steam plume. Every place is checked by a ray down onto
## the roof first (nothing is built where the roof is not), and kept 5 m from any sign. `--no-env477-bank` = off.
const Kit := preload("res://scripts/level/env361/env361_kit.gd")
const K5 := preload("res://scripts/level/env451/env451_kit.gd")
const K7 := preload("res://scripts/level/env477/env477_kit.gd")
const A4 := preload("res://scripts/level/env402/env402_air.gd")
const VIS := 110.0
const ROOF_Y := 5.0

## the roof under (x, z), or INF when there is none at about ROOF_Y
static func roof(L, x: float, z: float) -> float:
	var h := K7.ray(L, Vector3(x, 20.0, z), Vector3(x, 0.5, z))
	if h.is_empty() or absf((h.position as Vector3).y - ROOF_Y) > 0.4:
		if OS.get_cmdline_user_args().has("--env477-log"): print("[env477] no roof at ", Vector2(x, z), ": ", "none" if h.is_empty() else str(h.position) + " " + str(h.collider))
		return INF
	return (h.position as Vector3).y

static func build(L, B, host: Node3D) -> void:
	var log_on := OS.get_cmdline_user_args().has("--env477-log")
	var f := Vector2(17.5, 39.5)
	var y := roof(L, f.x, f.y)
	if y != INF and not K7.near_sign(L, Vector3(f.x, y, f.y), 5.0):
		K5.pennant(B, host, Vector3(f.x, y, f.y), 2.8, Color(0.2, 0.58, 0.62))
		if log_on: print("[env477] bank pennant at ", Vector3(f.x, y, f.y))
	elif log_on: print("[env477] bank pennant skipped (no roof or a sign near)")
	var s2 := Vector2(16.6, 41.6)
	y = roof(L, s2.x, s2.y)
	if y != INF:
		var p := Vector3(s2.x, y, s2.y)
		B.add("stack477", Kit.ucyl(), Kit.paint("stack477", Color(0.55, 0.5, 0.46), 0.7, 0.3), Transform3D(Basis().scaled(Vector3(0.42, 1.9, 0.42)), p + Vector3(0, 0.95, 0)))
		B.add("stackcap477", Kit.ucyl(), Kit.paint("stackcap477", Color(0.22, 0.22, 0.24), 0.6, 0.5), Transform3D(Basis().scaled(Vector3(0.56, 0.1, 0.56)), p + Vector3(0, 1.95, 0)))
		var e: CPUParticles3D = A4.plume(p + Vector3(0, 2.05, 0), 47)
		e.name = "E477_near_plume_bank"
		(e.mesh as QuadMesh).size = Vector2(0.45, 0.7); e.amount = 12
		host.add_child(e)
		if log_on: print("[env477] bank stack at ", p)
