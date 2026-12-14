## foliage375 (plants look full, not like cards), early half: the plant shaders are patched before anything loads,
## draws or copies them. See scripts/level/foliage375/foliage375.gd.
static func build(_L) -> void:
	var F := preload("res://scripts/level/foliage375/foliage375.gd")
	if F.wanted(): F.patch_shaders()
