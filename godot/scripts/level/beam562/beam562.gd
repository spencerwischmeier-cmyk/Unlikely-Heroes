extends RefCounted
## beam562 (PC only, `--no-beam562` leaves it out): the Signal Mast's dish beam and wind streaks (mast_build.gd).
## The beam was a 16-sided cone striped with seven fat bars that stopped short at its end, with 24-sided rings; the
## gusts blew plain white sticks. The beam now carries pulses that shoot outward and trail off, thin threads winding
## round it, and thins out into the sky; the rings are round, light at their middle and fade as they go; the wind
## streaks taper to nothing. Same places, sizes, colours, timing and average strength.

static var ON: bool = not OS.get_cmdline_user_args().has("--no-beam562") and preload("res://scripts/device.gd").tier() == "pc"

## The cone's far end is UV.y 0 and its foot 0.5 (a cylinder's side only uses half the texture).
const BEAM := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 col : source_color = vec4(0.3, 0.95, 1.0, 1.0);
uniform float power = 0.0;
uniform float core = 1.0;
void fragment() {
	float along = 1.0 - clamp(UV.y * 2.0, 0.0, 1.0);
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float ph = fract(TIME * 1.3 - along * 5.0);
	float pulse = 0.42 + 0.95 * smoothstep(0.0, 0.05, ph) * exp(-3.5 * ph);
	float a = UV.x * TAU;
	float th = pow(0.5 + 0.5 * sin(a * 3.0 + along * 30.0 - TIME * 6.0), 8.0) + pow(0.5 + 0.5 * sin(a * 2.0 - along * 21.0 - TIME * 4.0), 10.0);
	float fade = smoothstep(0.0, 0.02, along) * (1.0 - smoothstep(0.45, 1.0, along));
	ALBEDO = col.rgb * power * pow(facing, 2.0) * pulse * (0.62 + 0.9 * th) * fade * core;
}
"""
## The ring's distance is read from its size (mast_fx.gd grows it from 0.9 to 3.2 on the way out).
const RING := """
shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;
uniform vec4 col : source_color = vec4(0.3, 0.9, 1.0, 1.0);
void fragment() {
	float u = clamp((length(MODEL_MATRIX[0].xyz) - 0.9) / 2.3, 0.0, 1.0);
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = col.rgb * 1.8 * pow(facing, 1.6) * smoothstep(0.0, 0.08, u) * (1.0 - smoothstep(0.65, 1.0, u));
}
"""

static func beam_code(old: String) -> String:
	return preload("res://scripts/level/g640/g640.gd").add(BEAM) if ON else old

static func cone(cm: CylinderMesh) -> void:
	if ON: cm.radial_segments = 48; cm.rings = 6

static func ring_mat(old: Material) -> Material:
	if not ON: return old
	var sh := Shader.new(); sh.code = preload("res://scripts/level/g640/g640.gd").add(RING)
	var m := ShaderMaterial.new(); m.shader = sh; return m

static func ring(tor: TorusMesh) -> void:
	if ON: tor.rings = 64; tor.ring_segments = 12

## Wind streaks: two crossed slivers, clear at both ends, that also come and go over their short life.
static func streaks(p: CPUParticles3D, m: StandardMaterial3D) -> void:
	if not ON: return
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ax: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
		var line := [[-0.8, 0.0, 0.0], [-0.35, 0.012, 0.45], [0.4, 0.022, 1.0], [0.7, 0.012, 0.6], [0.8, 0.0, 0.0]]
		for i in line.size() - 1:
			var a: Array = line[i]; var b: Array = line[i + 1]
			var pts := [[a, -1.0], [b, -1.0], [b, 1.0], [a, -1.0], [b, 1.0], [a, 1.0]]
			for q in pts:
				var e: Array = q[0]
				st.set_normal(ax.cross(Vector3.UP)); st.set_color(Color(1, 1, 1, e[2])); st.add_vertex(ax * e[1] * q[1] + Vector3(0, e[0], 0))
	p.mesh = st.commit()
	m.vertex_color_use_as_albedo = true; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.albedo_color.a = 0.5
	var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 0)); g.set_color(1, Color(1, 1, 1, 0)); g.add_point(0.15, Color.WHITE); g.add_point(0.7, Color.WHITE)
	p.color_ramp = g
