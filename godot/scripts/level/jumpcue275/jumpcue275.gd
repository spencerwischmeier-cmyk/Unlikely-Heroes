extends MeshInstance3D
## jumpcue275: a soft contact dot under Vesk while he's in the air, so you can judge where a jump lands.
## The sun sits 30 degrees up, so his real shadow falls ~1.7 x his height away from his feet and mostly misses
## the ledge he's aiming at (see /mnt/project-files/manager/jumpcue275/report.md). The dot marks the spot
## straight below him instead. One unshaded quad, one ray a frame, only while airborne: cheap on phones.
## Fades in from 0.12 m off the ground (full by 0.5 m, so small hops onto crates show it too), fades out past 8-14 m, off on the ground. No art: drawn in the shader.
## `--no-jumpcue275` turns it off.
static var ON := not OS.get_cmdline_user_args().has("--no-jumpcue275")

const SH := """
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform float a = 0.0;
void fragment() {
	float r = length(UV - vec2(0.5)) * 2.0;
	ALBEDO = vec3(0.03, 0.03, 0.04);
	ALPHA = a * (1.0 - smoothstep(0.3, 1.0, r));
}
"""
var mat: ShaderMaterial
var alpha := 0.0     # what's drawn now (read by the probe)
var hit_y := 0.0

func _ready() -> void:
	name = "Jumpcue275Dot"
	var q := QuadMesh.new(); q.size = Vector2.ONE; q.orientation = PlaneMesh.FACE_Y
	mesh = q
	var s: Shader = preload("res://scripts/level/o618/once618.gd").of(SH)   # o618: one object a text
	mat = ShaderMaterial.new(); mat.shader = s; mat.render_priority = -1
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	top_level = true
	visible = false
	preload("res://scripts/level/contact445/contact445.gd").dot_setup(self)   # contact445: placed each frame from drawn positions

func _process(dt: float) -> void:
	var p = Game.player
	var want := 0.0
	var pos := Vector3.ZERO
	var nrm := Vector3.UP
	var h := 0.0
	if p and is_instance_valid(p) and p.is_visible_in_tree() and not (p.grounded or p.riding):
		var f: Vector3 = p.get_global_transform_interpolated().origin
		var q := PhysicsRayQueryParameters3D.create(f + Vector3(0, 0.3, 0), f + Vector3(0, -16.0, 0))
		q.exclude = [p.get_rid()]; q.collision_mask = 1
		var r := p.get_world_3d().direct_space_state.intersect_ray(q)
		if r and r.normal.y > 0.55:
			pos = preload("res://scripts/level/contact445/contact445.gd").hit_drawn(r); nrm = r.normal; h = f.y - pos.y   # contact445: on a moving deck, the deck as drawn
			want = smoothstep(0.12, 0.5, h) * (1.0 - smoothstep(8.0, 14.0, h))
	# quick in, a touch slower out (a landing hides it in a few frames, no pop)
	alpha = move_toward(alpha, want, dt * (20.0 if want > alpha else 6.0))
	visible = alpha > 0.01
	if want > 0.0:
		hit_y = pos.y
		var sz := lerpf(0.55, 0.85, clampf(h / 8.0, 0.0, 1.0))
		var x := nrm.cross(Vector3.FORWARD).normalized() if absf(nrm.z) < 0.99 else Vector3.RIGHT
		var b := Basis(x, nrm, x.cross(nrm)).orthonormalized().scaled(Vector3(sz, 1, sz))
		global_transform = Transform3D(b, pos + nrm * 0.03)
	mat.set_shader_parameter("a", 0.42 * alpha)

