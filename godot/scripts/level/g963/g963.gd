extends RefCounted
## g963 (`--no-g963` = as before; PC only): raised and tilted steel that wore the ground's floor.
## The floor pass (ground.gd) gives every block of plain deck the floor of the area it stands in. For five pieces of steel (and
## one table top) that is wrong: moss and puddles on a gangway, pier planks on a landing, wet concrete on a mezzanine.
##   BRONZE  the walkways' tread plate as it is
##   STEEL   the same plate in cold steel, as g935's boarding ramp
##   WOOD    boards of the size of a table
## Only what is drawn: colliders, footsteps, dust and the floor pass's own list keep the old kind.
const Device := preload("res://scripts/device.gd")
const M := preload("res://scripts/mats.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g963") and Device.tier() == "pc" and not Device.lite()

enum { BRONZE, STEEL, WOOD }
## [the middle of the top of the piece's box in the finished level, its kind]
const PIECES := [
	[Vector3(-5.10, 6.00, 103.60), BRONZE],      # the junkyard halt's gangway, up to the bronze gantry
	[Vector3(40.20, 4.80, 124.20), BRONZE],      # the platform on four posts by the ship's hull
	[Vector3(146.40, 3.98, 30.00), STEEL],       # the Sky Berth's boarding ramp ...
	[Vector3(151.25, 4.00, 30.00), STEEL],       # ... and the landing it leads to
	[Vector3(137.70, 5.00, 20.30), STEEL],       # the depot's mezzanine
	[Vector3(138.00, 3.00, 30.50), STEEL],       # the depot's loading platform at the end of the belt
	[Vector3(82.20, 4.80, -6.20), WOOD],         # the turbine crew's card table
]
const NEAR := 0.15
static var _steel: ShaderMaterial = null

## the floor pass has just laid its floor on `g`, whose top's middle is `at`; `tread` = its tread plate
static func dress(g: GeometryInstance3D, at: Vector3, tread: ShaderMaterial) -> void:
	if not ON: return
	for p in PIECES:
		if (p[0] as Vector3).distance_squared_to(at) > NEAR * NEAR: continue
		match p[1]:
			BRONZE: g.material_override = tread
			STEEL:
				if _steel == null:
					_steel = tread.duplicate()
					_steel.set_shader_parameter("tint", Color(0.74, 0.77, 0.82)); _steel.set_shader_parameter("side_tint", Color(0.5, 0.53, 0.58))
				g.material_override = _steel
			WOOD: g.material_override = M.wood(Color(0.62, 0.42, 0.3))
		return
