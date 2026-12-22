extends RefCounted
## text495: the objectives' wording (scripts/level/text495/text495.gd). Late file: after every file that sets one
## (w_ / x_ polish, zzz_obj203). `--no-text495` = the old words.

static func build(L) -> void:
	preload("res://scripts/level/text495/text495.gd").zones(L)
