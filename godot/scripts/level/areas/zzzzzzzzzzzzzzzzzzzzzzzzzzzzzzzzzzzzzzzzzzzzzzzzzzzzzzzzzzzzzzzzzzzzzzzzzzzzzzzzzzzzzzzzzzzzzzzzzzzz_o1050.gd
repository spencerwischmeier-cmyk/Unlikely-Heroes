extends RefCounted
## o1050: late file, after spec346 and img499. The floor and the painted steel cost less, PC only (level/o1050/o1050.gd).
## `--no-o1050` = off.
static func build(_L) -> void:
	var O := preload("res://scripts/level/o1050/o1050.gd")
	if O.wanted():
		O.patch_all()
		print("[o1050] patched %s%s" % [O.patched.values(), (" failed %s" % O.failed) if not O.failed.is_empty() else ""])
