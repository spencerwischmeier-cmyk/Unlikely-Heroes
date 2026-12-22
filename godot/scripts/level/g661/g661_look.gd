extends "res://scripts/level/img496/img496.gd"
## img496's look for a plain material, but its shaders come out with g661's line in them, so the ones without are never compiled.
## Only plain() is used; it is never put in the level.
var make: Callable               # text -> shader
var rim := false                 # the turbines' cloth has rim light, which img496's shader hasn't

func _shader(defs: String) -> Shader:
	var code := "shader_type spatial;\nrender_mode %s;\n" % ("cull_disabled" if defs.contains("TWO") else "cull_back")
	for d in defs.split(" ", false): code += "#define %s\n" % d
	code += (load(CODE) as ShaderInclude).code + "\n"      # (as an #include line comes out)
	if rim: code = code.replace("void fragment() {", "uniform vec2 g661_rim;\nvoid fragment() {\n\tRIM = g661_rim.x;\n\tRIM_TINT = g661_rim.y;")
	return make.call(code)
