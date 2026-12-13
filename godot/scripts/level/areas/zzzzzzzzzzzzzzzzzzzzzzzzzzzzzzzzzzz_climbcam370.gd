extends RefCounted
## climbcam370: late file. Adds the Vesk-only wedge fillers the re-aimed walker found (scripts/level/climbcam370/wedge370.gd).
## The camera part needs no node (camera_rig calls climbcam370.gd). `--no-climbcam370` = off.
static func build(L) -> void:
	if preload("res://scripts/level/climbcam370/climbcam370.gd").ON:
		var n: Node = load("res://scripts/level/climbcam370/wedge370.gd").new(); n.name = "Wedge370"; L.add_child(n)
