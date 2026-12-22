extends RefCounted
## faint517: vfx76's chimney smoke, generator exhaust, vent steam and bench sparks can be seen (PC). The smoke was the
## colour of the sky behind it (a puff changed the picture by a few percent), and sparks were round dots.
## Puffs now use one of four shaded billows (lit from above, so they no longer spin) in a tone that stands off the sky;
## sparks are thin streaks along their flight with the same area and colour. Same emitters, places, life and drift;
## the one chimney and the four generators get more, softer puffs that start at the cap, so they read as a plume.
## Own meshes and materials: air150 and air496 borrow vfx76's. `--no-faint517` = off; phones are unchanged.

const Device := preload("res://scripts/device.gd")
const SHEET := "res://scripts/level/faint517/billow.png"      # 2 x 2 billows, made with numpy

static var ON := not OS.get_cmdline_user_args().has("--no-faint517")

## kind -> [tone, peak alpha, puff size against vfx76's, puffs, share of its life a puff takes to appear]
const PUFFS := {
	smoke = [Color(0.48, 0.45, 0.44), 0.48, 1.3, 18, 0.06],
	exhaust = [Color(0.25, 0.24, 0.24), 0.58, 1.2, 10, 0.06],
	steam = [Color(1.0, 1.0, 1.0), 0.6, 1.2, 0, 0.18],      # 0: as many as before
}
const STREAK := Vector2(0.026, 0.19)

static func wanted() -> bool:
	return ON and Device.tier() == "pc"

static func apply(em: Array) -> void:
	var meshes := {}
	for e in em:
		var p: GPUParticles3D = e.p
		if e.kind == "spark":
			if not meshes.has("spark"): meshes["spark"] = _streak((p.draw_pass_1 as QuadMesh).material)
			p.draw_pass_1 = meshes["spark"]
			p.transform_align = GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY
		elif PUFFS.has(e.kind):
			var look: Array = PUFFS[e.kind]
			if look[3] > 0: p.amount = look[3]
			var q := p.draw_pass_1 as QuadMesh
			var k := "%s%s" % [e.kind, q.size]
			if not meshes.has(k): meshes[k] = _puff(q, look)
			p.draw_pass_1 = meshes[k]
			var pm := p.process_material as ParticleProcessMaterial
			pm.angle_min = -20.0; pm.angle_max = 20.0
			pm.anim_offset_min = 0.0; pm.anim_offset_max = 1.0
			var g: Gradient = (pm.color_ramp as GradientTexture1D).gradient
			g.set_color(1, Color(1, 1, 1, look[1])); g.set_offset(1, look[4])

static func _puff(q: QuadMesh, look: Array) -> QuadMesh:
	var m := (q.material as StandardMaterial3D).duplicate() as StandardMaterial3D
	m.albedo_texture = load(SHEET); m.albedo_color = look[0]
	m.particles_anim_h_frames = 2; m.particles_anim_v_frames = 2; m.particles_anim_loop = false
	var o := QuadMesh.new(); o.size = q.size * look[2]; o.material = m
	return o

static func _streak(was: StandardMaterial3D) -> QuadMesh:
	var m := was.duplicate() as StandardMaterial3D
	m.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED     # the emitter turns them: along the flight, facing the lens
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var o := QuadMesh.new(); o.size = STREAK; o.material = m
	return o
