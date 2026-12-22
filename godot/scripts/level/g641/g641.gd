extends RefCounted
## g641 (PC only, `--no-g641` = off): the panic fires' flames, embers and light smoke (chaos.gd) in the colours they are written in.
## Forward+ reads particle colours as linear light, so orange flames came out pale yellow (written ff6b1a, drawn ffad59). Same
## fault and cure as true583, which did the dark smoke. The Compatibility renderer always showed them as written.
## g641_bench.gd prints written against drawn colours for each.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g641") and preload("res://scripts/device.gd").tier() == "pc"

static func flame(m: ShaderMaterial) -> void:
	if ON: m.set_shader_parameter("g641", true)

static func smoke(m: ShaderMaterial) -> void:
	if ON: m.set_shader_parameter("true583", true)      # the dark smoke has it already

static func ember(m: StandardMaterial3D) -> void:
	if ON: m.vertex_color_is_srgb = true
