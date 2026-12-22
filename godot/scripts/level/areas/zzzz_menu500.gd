extends RefCounted
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--menu500-time"): L.add_child((load("res://scripts/level/menu500/menu500_time.gd") as Script).new())
