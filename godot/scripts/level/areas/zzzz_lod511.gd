extends RefCounted
## lod511: the node that fills in the finished far versions, and the picture check (dev only). The piece itself is called from chaos.gd, routes_look.gd and market_look.gd.
static func build(L) -> void:
	if load("res://scripts/level/lod511/lod511.gd").on(): L.add_child((load("res://scripts/level/lod511/lod511_settle.gd") as Script).new())
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--lod511-look="): L.add_child((load("res://scripts/level/lod511/lod511_look.gd") as Script).new())
