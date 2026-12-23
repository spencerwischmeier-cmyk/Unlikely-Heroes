extends RefCounted
## g878 (`--no-g878` = as before; PC only): small things standing inside each other, all areas. Builds on g811 (terrace only).
##   tidy    nineteen things (six more with g905) the panic dropped lay inside a neighbour (a suitcase in a duffel bag, sandbags in rubble, a cone in a
##           rock). Each lies a step aside now (0.3 to 2.3 m); found by comparing the drawn shapes of 21,000 small things
##   react   React44's and React73's loose things step aside in every area, not only on the terrace, and keep out of the
##           wheelbarrow that stands in the gardens (g811.gd asks here)
## Places only: nothing new, no colliders, no random draws.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g878") and Device.tier() == "pc" and not Device.lite()
const TUFT := 0.45      # g811 took a tuft of leaves for 25 cm
static var LOG: bool = OS.get_cmdline_user_args().has("--g878-log")

## Chaos node -> prop -> which one -> how far it moves
const MOVE := {
	Chaos_scatter_docks = { sandbags = { 0: Vector3(0.85, 0, 0.85) }, suitcase_mustard = { 0: Vector3(0, 0, -0.5) }, duffel = { 0: Vector3(0.28, 0, 0.28) } },
	Chaos_scatter_west = { duffel = { 9: Vector3(-0.37, 0, 0.15) }, suitcase_teal = { 13: Vector3(-0.3, 0, 0) } },
	Chaos_approach = { duffel = { 3: Vector3(-0.6, 0, 0) }, suitcase_mustard = { 1: Vector3(-0.21, 0, 0.21) } },
	Chaos_scrapline = { duffel = { 2: Vector3(0.23, 0, -0.55), 9: Vector3(0.21, 0, -0.21), 11: Vector3(0.49, 0, 0.49) }, suitcase_teal = { 6: Vector3(1.41, 0, -1.41) } },
	Chaos_market = { suitcase_teal = { 1: Vector3(-0.19, 0, 0.46) }, cone = { 0: Vector3(0.5, 0, 0) } },
	Chaos_gangway = { "cone": { 0: Vector3(0.4, 0, 0), 1: Vector3(-0.28, 0, -0.28) }, "kit/crate_small": { 3: Vector3(1.4, 0, 0), 4: Vector3(0.28, 0, -1.06), 5: Vector3(2.22, 0, -0.6) } },      # g905: a pile of boxes in each other and in a container
	Chaos_balloon_line = { duffel = { 2: Vector3(0.43, 0, 0.25) } },
}
## [place, radius]: things React44 and React73 can't see because they have no collider
const TAKEN := [[Vector3(-64.2, 9.0, 1.3), 1.0], [Vector3(-61.0, 9.0, 2.3), 1.5], [Vector3(-62.6, 9.0, 3.3), 0.8], [Vector3(-65.6, 9.0, 2.4), 1.0]]      # the wheelbarrow, the greenhouse, the hedge, the sacks and the rake

## chaos.gd flush(): the places of one kind of prop, before they are drawn
static func tidy(node: Node, kind: String, xfs: Array) -> void:
	if not ON or not MOVE.has(String(node.name)): return
	var m: Dictionary = MOVE[String(node.name)].get(kind, {})
	for i: int in m:
		if i >= xfs.size(): continue
		var x: Transform3D = xfs[i]
		if LOG: _check.call_deferred(node, kind, x.origin, m[i])
		x.origin += m[i]; xfs[i] = x

## `--g878-log`: is there the same floor under the new place?
static func _check(node: Node3D, kind: String, from: Vector3, by: Vector3) -> void:
	await node.get_tree().create_timer(25.0).timeout
	var y := []
	for at in [from, from + by]:
		var p: Vector3 = node.to_global(at)
		var h := node.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.6, p + Vector3.DOWN * 3.0))
		y.append(snappedf(h.position.y, 0.01) if h else INF)
	print("[g878] %s %s at %s: floor %s -> %s%s" % [node.name, kind, node.to_global(from).snappedf(0.1), y[0], y[1], "" if absf(y[0] - y[1]) < 0.06 else "  UNEVEN"])
