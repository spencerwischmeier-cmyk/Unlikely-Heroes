extends RefCounted
## g752: early file (before the level draws). Switches on the junk blocks' crisp rust up close, PC only (level/g752/g752.gd).
const OFF := "const float g752 = 0.0;"

static func build(_L) -> void:
	if not preload("res://scripts/level/g752/g752.gd").sharp(): return
	var sh := load("res://shaders/kitbash.gdshader") as Shader
	if sh != null and sh.code.contains(OFF): sh.code = sh.code.replace(OFF, "const float g752 = 1.0;")
