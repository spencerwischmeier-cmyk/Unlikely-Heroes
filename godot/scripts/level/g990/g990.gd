extends RefCounted
## g990 (`--no-g990` = as before; PC only): things dressed as what they are not. The dressing passes take every upright collider for
## a house wall and every block of plain deck for ground.
##   cargo   window boxes, shutters and drain pipes hung on cargo containers, and window boxes and shutters on the bare walls of
##           the cargo hall. The boxes and pipes are left out; where shutters hung there is an air vent now (look64's own)
##   market  hanging pots and posters on the sides of the stairs (and on the food steamer and a vent stack, where the drawn-wall check of market547 dropped them already): left out
##   scrap   four big scrap boxes in the junkyard had the yard's ground on top, moss and puddles too: now rusty tread plate
## Same random draws, so nothing else moves. No colliders.
const Device := preload("res://scripts/device.gd")
const G904 := preload("res://scripts/level/g904/g904.gd")      # where the market's stairs are
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g990") and Device.tier() == "pc" and not Device.lite()
static var LOG: bool = OS.get_cmdline_user_args().has("--g990-log")

const HALL := Rect2(113.9, 13.9, 28.3, 32.4)      # the depot's cargo hall
const VENT_Y := 1.45      # the vent's middle, where shutters hung

static func _host(T: Transform3D, space: PhysicsDirectSpaceState3D) -> Object:
	var h := space.intersect_ray(PhysicsRayQueryParameters3D.create(T * Vector3(0, 1.4, 0.4), T * Vector3(0, 1.4, -0.25), 1))
	return h.get("collider")

## true for a wall spot (z = out of the wall) on a cargo container; with `hall`, on the cargo hall's walls too
static func cargo(kind: String, T: Transform3D, space: PhysicsDirectSpaceState3D, hall := true) -> bool:
	if not ON: return false
	var is_it := hall and HALL.has_point(Vector2(T.origin.x, T.origin.z))
	var host := _host(T, space)
	if not is_it and host is Node:
		for c in (host as Node).get_children():
			if not (c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D): continue
			var s := ((c as CollisionShape3D).shape as BoxShape3D).size
			var wide := minf(s.x, s.z); var long := maxf(s.x, s.z)
			is_it = is_it or (absf(s.y - 2.45) < 0.12 and absf(wide - 2.45) < 0.12 and long > 4.5 and long < 7.0)
	if is_it and LOG: print("[g990] ", kind, " at ", T.origin.snappedf(0.01), " left out")
	return is_it

## true for a place in the market where no pot or poster belongs: a stair's side, the food steamer, the vent stack
static func odd(kind: String, T: Transform3D, space: PhysicsDirectSpaceState3D) -> bool:
	if not ON: return false
	var is_it := false
	for s in G904.STAIRS: is_it = is_it or (s[0] as AABB).grow(0.35).has_point(T.origin)
	var host := _host(T, space)
	if host is Node:
		is_it = is_it or (host as Node).name == &"Steamer" or str((host as Node).get_parent().name).begins_with("vent_stack")
	if is_it and LOG: print("[g990] ", kind, " at ", T.origin.snappedf(0.01), " left out")
	return is_it

# ------------------------------------------------------------------ scrap boxes
## the middles of their tops in the finished level
const BOXES := [Vector3(15.3, 1.2, 148.6), Vector3(15.5, 2.4, 151.6), Vector3(12.6, 0.7, 146.0), Vector3(38.4, 1.2, 138.6)]
static var _plate: ShaderMaterial = null

## the floor pass has just laid its floor on `g`, whose top's middle is `at`; `tread` = its tread plate
static func dress(g: GeometryInstance3D, at: Vector3, tread: ShaderMaterial) -> void:
	if not ON: return
	for p: Vector3 in BOXES:
		if p.distance_squared_to(at) > 0.02: continue
		if _plate == null:
			_plate = tread.duplicate()
			_plate.set_shader_parameter("puddles", 0.0); _plate.set_shader_parameter("oil", 0.15)
			_plate.set_shader_parameter("tint", Color(1.0, 0.72, 0.54)); _plate.set_shader_parameter("side_tint", Color(0.9, 0.66, 0.5))
		g.material_override = _plate
