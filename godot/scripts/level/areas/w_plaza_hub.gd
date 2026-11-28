extends RefCounted
## The Dock Plaza as the hub (late file: final coordinates): district fingerposts inside the welcome arch and by
## the north gate (scripts/level/plaza/plaza_hub.gd).
##   --no-plaza-look   leave the plaza as it was (for before/after shots)

const Hub := preload("res://scripts/level/plaza/plaza_hub.gd")

static func build(L) -> void:
	Hub.build(L)
