extends RefCounted
## ground321: the junkyard stain layer brought down to the floor, react44 scrap/bottle heights, ground316 on phones
## (scripts/level/ground321/). Late file. `--no-ground321` leaves it out.
static func build(L) -> void:
	const G := preload("res://scripts/level/ground321/ground321.gd")
	if G.on(): G.build(L)
