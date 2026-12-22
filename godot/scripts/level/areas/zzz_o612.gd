extends RefCounted
## o612 (far versions for the 2026-12-22 close-up shapes): see scripts/level/o612/o612.gd. `--no-o612` = off. Late, after look64 made its wall pieces.
static func build(L) -> void:
	preload("res://scripts/level/o612/o612.gd").trim(preload("res://scripts/level/trim530/trim530.gd")._made)
	if OS.get_cmdline_user_args().has("--o612-census"): L.add_child((load("res://scripts/level/o612/o612_census.gd") as Script).new())
