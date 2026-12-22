extends RefCounted
## puff510 (`--no-puff510` leaves it out; PC only, on top of fx495): every puff of fight smoke, dust and blast fire was
## the same flat, blurry 128 px blob, so a cloud read as a stack of discs. Puffs now pick one of four billows
## (textures/fx/puff510.png, art/puff510_textures.py) shaded from above. Same counts, sizes, colours, life and
## see-through. Smoke and dust only lean a little so the light stays on top; fire still turns any way.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-puff510") and preload("res://scripts/device.gd").tier() == "pc"
const LEAN := 24.0

## fx495's styled material for smoke, dust and fire
static func look(m: StandardMaterial3D) -> void:
	if not ON: return
	m.albedo_texture = load("res://textures/fx/puff510.png")
	m.particles_anim_h_frames = 2; m.particles_anim_v_frames = 2; m.particles_anim_loop = false

## the emitter for one burst (`fire`: it lights itself, so any turn will do)
static func burst(p: CPUParticles3D, fire: bool) -> void:
	if not ON: return
	p.anim_offset_min = 0.0; p.anim_offset_max = 1.0
	if not fire: p.angle_min = -LEAN; p.angle_max = LEAN

static func reset(p: CPUParticles3D) -> void:
	p.anim_offset_min = 0.0; p.anim_offset_max = 0.0
