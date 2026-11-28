extends RefCounted
## The Crane Yard look pass (late file: final coordinates). Grudd's work site round the gate island, Container
## Row and the lift-bridge approach: site office and canteen pads, the GRUDD WORKS billboard, floodlight towers,
## joke warning signs and barriers (scripts/level/yard/yard_look.gd), and the "yard_site" grade in
## systems/area_mood.gd. Nothing inside the story fight rects or the arena.
##   --no-yard-look   leave the yard as it was (for before/after shots)

const Look := preload("res://scripts/level/yard/yard_look.gd")
const S := preload("res://scripts/level/layout/spread.gd")

static func build(L) -> void:
	if not S.on(): return
	Look.build(L)
