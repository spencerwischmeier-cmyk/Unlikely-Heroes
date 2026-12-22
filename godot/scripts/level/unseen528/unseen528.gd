extends RefCounted
## unseen528: the vent stacks' steam (docks_dressing.gd steam()) and the container yard's smoke (yard_kit.gd smoke()) can
## be seen (PC). Drawn shown and hidden, the picture hardly changed: flat see-through discs of the sky's own brightness.
## They get faint517's shaded billows and hold their density a little longer before they fade. Same emitters, places,
## counts, life and drift; still thin enough to see through (fix129 thinned them because they stood as white pillars).
## The arena's big stacks are left alone, so the Crane Bot fight looks the same. `--no-unseen528` = off; phones unchanged.

const Device := preload("res://scripts/device.gd")
const SHEET := "res://scripts/level/faint517/billow.png"

static var ON := not OS.get_cmdline_user_args().has("--no-unseen528")
static var SRGB := not OS.get_cmdline_user_args().has("--no-true528")

static func wanted() -> bool:
	return ON and Device.tier() == "pc"

## [colour at birth, colour in the middle of its life, card size against the old one]; both keep vfx255's fades and smoke383's drift
const STEAM := [Color(1.0, 0.99, 0.97, 0.4), Color(1.0, 1.0, 1.0, 0.24), 2.1]
const SMOKE := [Color(0.94, 0.88, 0.82, 0.45), Color(0.96, 0.93, 0.9, 0.28), 1.8]
const DARK := [Color(0.34, 0.31, 0.3, 0.55), Color(0.42, 0.39, 0.38, 0.32), 1.8]

static func dress(p: CPUParticles3D, look: Array) -> void:
	(p.mesh as QuadMesh).size *= look[2]                  # a billow fills less of its card than the old disc: neighbours overlap into one plume
	var m := p.material_override as StandardMaterial3D
	m.albedo_texture = load(SHEET); m.billboard_keep_scale = true
	m.vertex_color_is_srgb = SRGB       # true528: Forward+ read the tones above as linear light, so the dark smoke came out pale; no change on gl_compatibility
	m.particles_anim_h_frames = 2; m.particles_anim_v_frames = 2; m.particles_anim_loop = false
	p.anim_offset_min = 0.0; p.anim_offset_max = 1.0
	p.angle_min = -20.0; p.angle_max = 20.0
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.08, 0.5, 1.0])
	var c0: Color = look[0]; var c1: Color = look[1]
	g.colors = PackedColorArray([Color(c0, 0.0), c0, c1, Color(c1, 0.0)])
	p.color_ramp = g
