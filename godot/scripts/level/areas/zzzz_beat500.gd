extends RefCounted
static func build(L) -> void:
	if OS.get_cmdline_user_args().has("--beat500-time"): L.add_child((load("res://scripts/level/beat500/beat500_time.gd") as Script).new())
