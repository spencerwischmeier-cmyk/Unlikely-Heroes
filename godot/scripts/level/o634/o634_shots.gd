extends "res://scripts/level/shadow613/shadow613_shots.gd"
## o634 A/B (`--o634-shots=<prefix>`, dev; same flags as shadow613's): what the garden clumps' shadows cost and look like, before and after.
const GARDEN := [["gardens2", Vector3(-54.0, 11.5, -3.0), Vector3(-50, 9.0, 4)], ["hedge", Vector3(-52.0, 12.0, -16.0), Vector3(-51, 9.3, -9)],
	["trees", Vector3(-74.0, 12.5, -50.0), Vector3(-78, 9.0, -58)], ["mid", Vector3(-62, 13.5, -20), Vector3(-72, 8.5, -45)], ["over", Vector3(-46, 20, 8), Vector3(-70, 8.0, -40)],
	["market", Vector3(-68.0, 3.0, 43.0), Vector3(-74, 0.3, 48)], ["plaza", Vector3(-12, 3, 8), Vector3(-60, 9, -30)]]
static func arg() -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--o634-shots="): return a.get_slice("=", 1)
	return ""
func _init() -> void: who = "O634"; prefix = arg()
func _views() -> Array: return GARDEN
func _new(r: Array) -> Array: return [r[3]]
