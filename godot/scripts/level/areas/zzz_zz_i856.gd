extends RefCounted
## i856 (`--no-i856`, PC tier only): bots and the Crane Bot kick up the floor they touch (level/i856/i856.gd).
const I856 := preload("res://scripts/level/i856/i856.gd")
static func build(L: Node3D) -> void:
	FX.floor_tint = I856.tint if I856.on else Callable()
	for a in OS.get_cmdline_user_args():
		if a == "--i856-test": L.add_child(preload("res://scripts/level/i856/i856_test.gd").new())
