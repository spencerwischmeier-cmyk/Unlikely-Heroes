extends RefCounted
## g935 (2026-12-23, PC only, `--no-g935` = off): the depot, the Sky Berth, the Lantern Loft, the Chime Perch and the Wash Nook up close.
##   - g810's grime was laid round two crate stacks in the depot that the build takes away again two frames later: black frames on an
##     empty floor. It now waits until they are gone (g810.gd, WAIT).
##   - the updraft over the market's fans ended in a hard upright edge, like a pane of glass: its light thins out toward the outline.
##   - the boarding ramp of the Sky Berth was paved like the pier: now steel tread plate. Same collider, same footsteps.
##   - look64's notice boards hung over vents and fuse boxes and past the end of a container, with the notes off the board's left edge.
##     They slide along their own wall to a clear spot; the notes sit in the middle of the board.
const WAIT := 3                # frames the grime waits
const HALF := 0.45             # half a notice board
const CLEAR := { "vent": 0.38, "conduit": 1.25, "shutter": 0.8, "pipe": 0.25, "sill": 0.8 }      # half the width of what else hangs on the walls
static var ON: bool = preload("res://scripts/device.gd").tier() == "pc" and not OS.get_cmdline_user_args().has("--no-g935")
static var LOG: bool = OS.get_cmdline_user_args().has("--g935-log")

# ------------------------------------------------------------------ the updraft
## `code`: a see-through column's shader; its light goes to nothing where one looks along its side
static func edge(code: String) -> String:
	var end := code.rfind("}")
	if not ON or end < 0: return code
	return code.substr(0, end) + "	ALBEDO *= smoothstep(0.0, 0.7, abs(dot(normalize(NORMAL), normalize(VIEW))));      // g935\n}\n"

# ------------------------------------------------------------------ the ramp
static var _tread: Material = null

## marks a floor that is a steel ramp, before the floor pass
static func steel(mi: MeshInstance3D) -> void:
	if ON: mi.set_meta("g935_steel", true)

## the floor pass: `m` = what it would give the floor `g`, `tread` = its tread plate (bronze, the mast's)
static func floor_mat(g: GeometryInstance3D, m: Material, tread: ShaderMaterial) -> Material:
	if not ON or not g.has_meta("g935_steel"): return m
	if _tread == null:
		_tread = tread.duplicate()
		_tread.set_shader_parameter("tint", Color(0.74, 0.77, 0.82)); _tread.set_shader_parameter("side_tint", Color(0.5, 0.53, 0.58))
	return _tread

# ------------------------------------------------------------------ notice boards
## where along its wall a board hangs. `T`: the wall spot (z = out of the wall), `x`: look64's own roll, `placed`: look64's kinds ->
## [places]. The nearest clear place within 1.6 m that has the wall behind all of it, else `x`. NAN = no board: the face is hardly
## wider than one (a machine's cabinet, whose own louvres it covered).
static func board_x(T: Transform3D, x: float, placed: Dictionary, space: PhysicsDirectSpaceState3D) -> float:
	if not ON: return x
	var wide := 0
	for i in 41: wide += int(_hit(T, x - 2.0 + i * 0.1, 1.6, space))
	if wide < 16:
		if LOG: print("[g935] board at ", T.origin.snappedf(0.01), " left out, face ", wide * 0.1, " m")
		return NAN
	var taken := []
	var inv := T.affine_inverse()
	for k: String in CLEAR:
		for p: Vector3 in placed.get(k, []):
			var q := inv * p
			if absf(q.z) < 0.4 and absf(q.y) < 1.0 and absf(q.x) < 4.0: taken.append([q.x, CLEAR[k] + HALF + 0.08])
	for i in 33:
		var d := (i + 1) / 2 * 0.1 * (1.0 if i % 2 else -1.0)
		var at := x + d
		if taken.any(func(t: Array) -> bool: return absf(at - t[0]) < t[1]) or not _wall(T, at, space): continue
		if LOG and i > 0: print("[g935] board at ", T.origin.snappedf(0.01), " moved ", snappedf(d, 0.01))
		return at
	if LOG: print("[g935] board at ", T.origin.snappedf(0.01), " has no clear place")
	return x

static func _wall(T: Transform3D, x: float, space: PhysicsDirectSpaceState3D) -> bool:
	return _hit(T, x - HALF, 1.28, space) and _hit(T, x + HALF, 1.28, space) and _hit(T, x - HALF, 1.92, space) and _hit(T, x + HALF, 1.92, space)

static func _hit(T: Transform3D, x: float, y: float, space: PhysicsDirectSpaceState3D) -> bool:
	var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(T * Vector3(x, y, 0.5), T * Vector3(x, y, -0.15), 1))
	return not h.is_empty() and absf((T.affine_inverse() * (h.position as Vector3)).z) < 0.12

## a note's middle on the board, for column `i` (0, 1) with look64's own jitter `j`
static func note_x(i: int, j: float) -> float:
	return -0.2 + i * 0.4 + j if ON else -0.3 + i * 0.3 + j
