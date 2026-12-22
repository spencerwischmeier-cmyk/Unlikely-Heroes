extends RefCounted
## air582 (`--no-air582` = off; PC): look64's dressing hangs on what is drawn, not on what is solid.
## look64 finds its spots with rays, so it dressed the faces of collision boxes. Two kinds have nothing to see there:
##   RAIL  a railing's box is 0.25 m deep round a 0.1 m bar and open below it: rope hanks, hazard plates, life rings, rust runs and
##         salt stains hung 7 to 15 cm off it, between the posts. The things now sit on the bar (plate under its light strip); the stains
##         need a surface and are left out.
##   WALL  round models in a square box (fuel tanks, crane and turbine legs, floodlight poles) and things that are moved later:
##         window boxes, lamps and kerbs stood in the open beside them. Such a face is no wall: skipped the way look272 skips a buried one
##         (the same draws are made, so every other piece stays where it was).
const Device := preload("res://scripts/device.gd")
const ROUND := ["fuel_tanks", "dock_crane", "wind_turbine", "floodlight", "forklift", "pipes.glb", "D_pipes"]
const IN := 0.1                # m from the box's face towards the bar
const HANK_Y := 0.06           # up, so the hank's top is on the bar (0.95 to 1.05)
const PLATE_Y := 0.305         # up, so the plate's top is at the light strip (0.86)
static var ON: bool = not Device.phone() and not OS.get_cmdline_user_args().has("--no-air582")
static var stats := { rails = 0, walls = 0 }

static func thin(col: Object) -> bool:
	if not ON or not (col is StaticBody3D): return false
	for c in (col as Node).get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape is BoxShape3D:
			var s: Vector3 = ((c as CollisionShape3D).shape as BoxShape3D).size
			return absf(minf(s.x, s.z) - 0.25) < 0.001 and absf(s.y - 1.1) < 0.001
	return false

static func no_wall(col: Object) -> bool:
	if not ON or not (col is CollisionObject3D): return false
	var hit := col is AnimatableBody3D
	if not hit:
		var top := (col as Node).get_parent()
		if top == null or top == Game.level or top is MeshInstance3D: return false
		for r in ROUND:
			if String(top.name).contains(r): hit = true
		if not hit and top.get_child_count() < 12:
			for m in top.find_children("*", "MeshInstance3D", true, false):
				if (m as MeshInstance3D).mesh == null: continue
				for r in ROUND:
					if (m as MeshInstance3D).mesh.resource_path.contains(r): hit = true
				break
	if hit: stats.walls += 1
	return hit
