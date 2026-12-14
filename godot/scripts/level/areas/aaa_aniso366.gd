extends RefCounted
## aniso366, first thing in the level build: the shared shader files' plain-mipmap samplers go anisotropic before
## anything copies or draws them (PC tier only, `--no-aniso366` leaves them). See scripts/level/aniso366/aniso366.gd.
static func build(_L) -> void:
	var A := preload("res://scripts/level/aniso366/aniso366.gd")
	if A.wanted(): A.patch_files()
