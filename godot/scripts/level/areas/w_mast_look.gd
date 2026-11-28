extends RefCounted
## The Signal Mast look pass (late file: final coordinates; runs before the routes look, the chaos scatter and
## the floors). A broadcast-station identity: the station office with neon call letters, a transformer yard,
## an antenna farm, crew kiosks, cable runs and blinking signal lamps (scripts/level/mast/mast_look.gd), and
## the "mast" grade in systems/area_mood.gd. Nothing on the dish deck or the relay pylon (story fights).
##   --no-mast-look   leave the mast as it was (for before/after shots)

const Look := preload("res://scripts/level/mast/mast_look.gd")
const S := preload("res://scripts/level/layout/spread.gd")

static func build(L) -> void:
	if not S.on(): return
	Look.build(L)
