extends RefCounted
## g1056: early file (before the level draws). The junk blocks' and the oil tank's rust stands out less, PC only (level/g1056/g1056.gd).
const OFF := "const float g1056 = 0.0;"

static func build(_L) -> void:
	if not preload("res://scripts/level/g1056/g1056.gd").on(): return
	var sh := load("res://shaders/kitbash.gdshader") as Shader
	if sh != null and sh.code.contains(OFF): sh.code = sh.code.replace(OFF, "const float g1056 = 1.0;")
