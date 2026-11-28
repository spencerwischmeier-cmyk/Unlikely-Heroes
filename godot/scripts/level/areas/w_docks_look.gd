extends RefCounted
## The Cargo Docks look pass (late file: final coordinates; runs before the routes look, the chaos scatter and
## the floors). Warehouse fronts, cranes, a sky-fish market, lanterns, bunting, bollards and mooring posts on
## Piers A, B and C (scripts/level/docks/docks_look.gd), and the "docks" grade in systems/area_mood.gd.
##   --no-docks-look   leave the docks as they were (for before/after shots)

const Look := preload("res://scripts/level/docks/docks_look.gd")
const S := preload("res://scripts/level/layout/spread.gd")

static func build(L) -> void:
	if not S.on(): return
	Look.build(L)
	L.debug_spots["docks_plaza"] = [Vector3(60, 0.1, 30), PI / 2]
