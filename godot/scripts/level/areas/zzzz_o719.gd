extends RefCounted
## o719: the far towers' sun shadows from a simpler shape (scripts/level/o719/o719.gd). `--no-o719` = off.
static func build(L) -> void:
	preload("res://scripts/level/o719/o719.gd").build(L.get_node_or_null("SkyWorld"))
