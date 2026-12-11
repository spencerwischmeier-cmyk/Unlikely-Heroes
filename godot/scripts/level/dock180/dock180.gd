extends Node
## dock180: Spencer's 9 Dec fixes for the off-world boarding area, the Skyline Cableway, Depot 7 and Bay 3.
## Built by areas/zzzz..._dock180.gd after every other area (final world coordinates); `--no-dock180` leaves all of it out
## (the removals made at the source files in w_routes.gd / docks_look.gd / evac.gd / depot.gd are switched by the same flag).
##  - Depot 7 / Bay 3 jib cranes: the two cranes swung their containers through the warehouse's west wall and the sky
##    berth's gangway ramp; both now point out over the open sky south of their piers.
##  - Forklifts: see dock180_forklift.gd (forks-first, a pallet of cargo on the forks, a route round the wreck).
var L: Node3D
const Spread := preload("res://scripts/level/layout/spread.gd")

func _ready() -> void:
	# this file is built in the first pass, before the Spread pass moves the docks: wait until the level is in its final place
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	if not await preload("res://scripts/level/flake265/flake265.gd").frame(self): return
	var A: Node = L.find_child("DocksAnim", true, false)
	if A == null: return
	_cranes(A)
	var F: Node = load("res://scripts/level/dock180/dock180_forklift.gd").new(); F.name = "Forklifts"
	F.A = A; F.L = L; add_child(F)

## jib cranes: [original pivot (x, z), new base yaw, new swing]
func _cranes(A: Node) -> void:
	for fix in [[Vector2(81.5, 47.5), PI * 0.5, 0.35], [Vector2(115.5, 40.0), PI * 0.5, 0.4]]:
		var want: Vector3 = Spread.at(Vector3(fix[0].x, 0.0, fix[0].y))
		for c in A.get("cranes"):
			var n: Node3D = c.node
			if Vector2(n.global_position.x - want.x, n.global_position.z - want.z).length() < 0.8:
				c.base = fix[1]; c.amp = fix[2]
