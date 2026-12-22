extends RefCounted
## metal507 (`--no-metal507` leaves it out; PC only): enemy hardware whose models came without textures was flat, clean
## plastic next to the chipped, worn skins of the bots it belongs to: the Crane Bot's jib, the work crew's riveter
## arm, and the sprockets, bolts and springs a bot bursts into. They get one shared worn-paint set
## (textures/worn_*.png, art/metal507_textures.py), mapped in the part's own space because these models have no texture
## coordinates. Same models, sizes, base colours, glow and hit flash.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-metal507") and preload("res://scripts/device.gd").tier() == "pc"
const MEAN_ALBEDO := 0.9      # of the texture (after sRGB), given back to the tint so the paint keeps its brightness
const MEAN_ROUGH := 0.46

## Give `m` (already the caller's own copy) the worn finish; `scale` is texture repeats per metre of the model.
## Skins that have a texture, and anything that glows by itself, are left alone.
static func wear(m: StandardMaterial3D, scale: float) -> void:
	if not ON or m.albedo_texture or m.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED: return
	if m.emission_enabled and m.emission_energy_multiplier > 0.0: return
	var c := m.albedo_color / MEAN_ALBEDO
	m.albedo_color = Color(minf(c.r, 1.0), minf(c.g, 1.0), minf(c.b, 1.0), m.albedo_color.a)
	m.albedo_texture = load("res://textures/worn_albedo.png")
	m.roughness_texture = load("res://textures/worn_rough.png")
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.roughness = minf(m.roughness / MEAN_ROUGH, 1.4)
	m.normal_enabled = true; m.normal_texture = load("res://textures/worn_normal.png"); m.normal_scale = 0.7
	m.uv1_triplanar = true; m.uv1_world_triplanar = false; m.uv1_triplanar_sharpness = 6.0
	m.uv1_scale = Vector3.ONE * scale; m.uv1_offset = Vector3(0.37, 0.21, 0.13)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

## The burst's bits: one worn copy per shared model material, kept.
static var _bits := {}      # material name -> worn copy
static func bit(m: Material) -> Material:
	if not ON or not (m is StandardMaterial3D): return m
	if not _bits.has(m.resource_name):
		var c := m.duplicate() as StandardMaterial3D
		wear(c, 4.0); _bits[m.resource_name] = c
	return _bits[m.resource_name]
