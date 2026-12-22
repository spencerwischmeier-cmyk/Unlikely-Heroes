extends RefCounted
## g632: the Dock Plaza's paving up close, on PC. The cobbles (also on the two viaducts) were drawn with a tiny copy
## of the same cobbles laid over them as "detail", and where the two layouts of stones meet both showed through each
## other. Now the joints sit lower than the stones, the layouts meet along a joint, and the stones have grain, pits
## and worn rims with sandy grit between them. The code is the `g632` part of shaders/ground.gdshader.
## Same textures, colours, tile size and colliders. `--no-g632` leaves it out.
const Device := preload("res://scripts/device.gd")
const ON := "uniform float g632 = 0.0;"
const OFF := "const float g632 = 0.0;"

static func wanted() -> bool:
	return Device.tier() == "pc" and not Device.lite() and not OS.get_cmdline_user_args().has("--no-g632")

static func apply(m: ShaderMaterial) -> void:
	if wanted(): m.set_shader_parameter("g632", 1.0)
	elif m.shader.code.contains(ON): m.shader.code = m.shader.code.replace(ON, OFF)   # nothing of it left in the shader
