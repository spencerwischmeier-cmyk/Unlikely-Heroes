extends RefCounted
## lod511's picture check (dev only); the piece itself is called from chaos.gd, routes_look.gd and market_look.gd.
static func build(L) -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lod511-look="): L.add_child((load("res://scripts/level/lod511/lod511_look.gd") as Script).new())
