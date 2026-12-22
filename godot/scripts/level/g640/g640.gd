extends RefCounted
## g640 (PC only, `--no-g640` = off): clean edges on the panic's fire and smoke (chaos.gd) and on the glow cones and beams.
##   fire    a flame's card showed as a pale rectangle wherever fog lies over it (every smoke column): the shader added its colour
##           without an alpha, so the engine added the fog's colour over the whole card. Its glow now goes through the alpha. The
##           card's bottom edge, which cut every flame's foot off in a straight line, is rounded off.
##   haze    the heat shimmer over a fire redraws the picture behind it as it was before any smoke, so it punched a rectangular
##           hole in its own fire's smoke. It is drawn first now, and the smoke over it.
##   lens    smoke and flames thin out as the camera comes close, as every other puff does (vfx255), instead of blinking out.
##   glow    add(): glow shaders without an alpha (mast beam and rings, yard lamp cones, market updraft) no longer pick up fog.
##   boxes   bird flocks (flock588) and the shimmer are kept while any part of them is in the picture.
## Same places, sizes, amounts, colours and motion. `--g640-probe` = g640_probe.gd.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g640") and preload("res://scripts/device.gd").tier() == "pc"

static func look(m: ShaderMaterial) -> void:
	if ON: m.set_shader_parameter("g640", true)

static func shimmer(mi: MeshInstance3D, size: float) -> void:
	if not ON: return
	(mi.material_override as ShaderMaterial).render_priority = -1
	mi.extra_cull_margin = size             # the card turns to the camera, its box does not

static func flock(mi: MultiMeshInstance3D) -> void:
	if ON: mi.extra_cull_margin = 1.8       # wing beats and bobbing, up to 1.3 times size

static func add(code: String) -> String:
	if not ON or code.contains("ALPHA") or code.contains("fog_disabled"): return code
	return code.replace("blend_add", "blend_add, fog_disabled")
