extends "res://scripts/level/shadow613/shadow613_shots.gd"
## o635 A/B (`--o635-shots=<prefix>`, dev; same flags as shadow613's): what the leaf balls' shadows cost and look like, before and after.
static func arg() -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with("--o635-shots="): return a.get_slice("=", 1)
	return ""
func _init() -> void: who = "O635"; prefix = arg()
func _views() -> Array: return [["market", Vector3(-68.0, 3.0, 43.0), Vector3(-74, 0.3, 48)], ["market2", Vector3(-60, 6, 40), Vector3(-80, 1, 60)],
	["plaza", Vector3(-12, 3, 8), Vector3(-60, 9, -30)], ["plaza2", Vector3(0, 4, 20), Vector3(0, 1, -10)], ["station", Vector3(-14, 2.6, 60), Vector3(-22, 0.5, 66)]]
func _new(r: Array) -> Array: return [r[3]]
