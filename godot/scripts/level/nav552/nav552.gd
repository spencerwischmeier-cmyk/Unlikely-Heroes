extends RefCounted
## nav552 (level 1, PC): each airship and freighter on the far lanes (docks/sky.gd _lanes) carries two signal lamps. They
## were placed as if the ship's middle were at its node, but the models stand on it, so both balls floated in the air a
## third of a ship's height below the hull. They now sit on the two sides of the hull, or of the balloon's basket, where it is widest,
## a little smaller.
## Same lamps, same colours and blinking. `--no-nav552` = as before.

const Device := preload("res://scripts/device.gd")

static func on() -> bool:
	return Device.tier() == "pc" and not OS.get_cmdline_user_args().has("--no-nav552")

static var _at := {}      # model -> [port, starboard] in ship heights, along the lane's own axes (fore, up, side)

## lamps: the two MeshInstance3D [port, starboard], children of the ship's lane node; way = the lane's direction
static func seat(model: String, ship: Node3D, lamps: Array, way: Vector3, h: float) -> void:
	if ship == null: return
	var side := way.cross(Vector3.UP).normalized(); var fore := way.normalized()
	var axes := Basis(fore, side.cross(fore), side)
	if not _at.has(model): _at[model] = _find(ship, axes, h, 0.24 if model == "airship" else 1.0)
	for k in 2:
		var lamp: MeshInstance3D = lamps[k]
		var ball := lamp.mesh as SphereMesh
		ball.radius = h * 0.028; ball.height = h * 0.056
		lamp.position = axes * (_at[model][k] * h)

## the widest place on each side, no higher than `top` of the ship's height (a balloon carries its lamps on the basket)
static func _find(ship: Node3D, axes: Basis, h: float, top: float) -> Array:
	var best := [-INF, -INF]; var at := [Vector3.ZERO, Vector3.ZERO]
	for mi: MeshInstance3D in ship.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null: continue
		var t := Transform3D(); var p: Node = mi
		while p != ship.get_parent() and p is Node3D: t = (p as Node3D).transform * t; p = p.get_parent()
		t = Transform3D(axes.inverse(), Vector3.ZERO) * t
		for s in mi.mesh.get_surface_count():
			for v: Vector3 in t * (mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				if v.y > h * top: continue
				# near the middle of the ship: fins and propellers stick out at the ends
				var off := absf(v.x) * 0.6
				if v.z - off > best[1]: best[1] = v.z - off; at[1] = v
				if -v.z - off > best[0]: best[0] = -v.z - off; at[0] = v
	return [at[0] / h - Vector3(0, 0, 0.012), at[1] / h + Vector3(0, 0, 0.012)]
