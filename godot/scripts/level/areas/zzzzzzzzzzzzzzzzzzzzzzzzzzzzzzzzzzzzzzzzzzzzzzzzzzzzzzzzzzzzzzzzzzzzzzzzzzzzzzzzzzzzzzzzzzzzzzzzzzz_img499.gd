extends RefCounted
## img499: late file. Windows, stripes and seams drawn in shaders don't sparkle, PC only (level/img499/img499.gd).
## `--no-img499` = off.
static func build(L) -> void:
	var I := preload("res://scripts/level/img499/img499.gd")
	if I.wanted():
		var c: Dictionary = I.patch_all(L)
		print("[img499] patched %s%s" % [c, (" failed %s" % I.failed) if not I.failed.is_empty() else ""])
