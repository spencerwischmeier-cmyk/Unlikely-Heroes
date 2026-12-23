extends RefCounted
## motion731 (2026-12-23, PC renderer only, `--no-o731b` = off): warm500 for the way particles move.
## A GPU emitter has two shaders: the look of its particles (warm500 draws those) and the program that moves them, one for each
## combination of its ParticleProcessMaterial's switches. The renderer builds that second one only when an emitter that needs it is
## first on screen, however long it has been in the level. Arriving at the Market Terrace showed the first smoke and the first
## leaves together: about 0.3 s in one frame with no script in it (manager/o731b/report.md).
## look() keeps one emitter for each program while warm500 walks the level; draw() shows a small copy of each in warm500's view.
## `--o731b-only` (tests): draw these and none of warm500's looks (add --no-o631).
static var ON := not OS.get_cmdline_user_args().has("--no-o731b")
const FR := preload("res://scripts/level/flake265/flake265.gd")
const KEEP := 4            # frames each copy stays
static var _held := {}     # program -> the material that keeps it alive (for the session: a level reload finds them done)

## what the engine writes a program from: a texture counts as there or not, the rest by its value
const TEX := ["angle_curve", "angular_velocity_curve", "anim_offset_curve", "anim_speed_curve", "damping_curve", "directional_velocity_curve",
	"hue_variation_curve", "linear_accel_curve", "orbit_velocity_curve", "radial_accel_curve", "radial_velocity_curve", "scale_curve",
	"scale_over_velocity_curve", "tangential_accel_curve", "velocity_limit_curve", "turbulence_influence_over_life", "color_ramp",
	"color_initial_ramp", "alpha_curve", "emission_curve", "emission_color_texture"]
const SW := ["particle_flag_align_y", "particle_flag_rotate_y", "particle_flag_disable_z", "particle_flag_damping_as_friction", "emission_shape",
	"sub_emitter_mode", "attractor_interaction_enabled", "collision_mode", "collision_use_scale", "turbulence_enabled", "particle_flag_inherit_emitter_scale",
	"use_rotation_3d", "use_rotation_velocity_3d", "use_scale_3d", "sub_emitter_keep_velocity"]

static func key(m: Material) -> String:
	if m is ShaderMaterial: return "shader %d" % ((m as ShaderMaterial).shader.get_instance_id() if (m as ShaderMaterial).shader else 0)
	var out := ""
	for t in TEX:
		var v = m.get(t)
		out += "-" if v == null else ("3" if v is CurveXYZTexture else "1")
	for s in SW: out += " %d" % int(m.get(s))
	return out

static func look(n: Node, out: Array) -> void:
	if not ON or not (n is GPUParticles3D): return
	var g := n as GPUParticles3D
	if g.process_material == null or g.draw_pass_1 == null: return
	var k := key(g.process_material)
	if _held.has(k): return
	_held[k] = g.process_material
	out.append([g.process_material, g.draw_pass_1, g.material_override])

## one a frame: each may take a while on a PC's first launch
static func draw(w: Node, root: Node3D, list: Array) -> void:
	var t := Time.get_ticks_msec()
	for i in list.size():
		var p := GPUParticles3D.new()
		p.process_material = list[i][0]; p.draw_pass_1 = list[i][1]; p.material_override = list[i][2]
		p.amount = 2; p.lifetime = 1.0; p.explosiveness = 1.0
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.visibility_aabb = AABB(-Vector3.ONE, Vector3.ONE * 2.0)      # always in the view, wherever its particles go
		root.add_child(p)
		if not await FR.frame(w): return
	for i in KEEP: if not await FR.frame(w): return
	for c in root.get_children(): if c is GPUParticles3D: c.queue_free()
	if OS.get_cmdline_user_args().has("--o731b-only"): w._todo.clear()
	if OS.get_cmdline_user_args().has("--warm500-times"): print("[o731b] %d particle programs prepared in %d ms" % [list.size(), Time.get_ticks_msec() - t])
