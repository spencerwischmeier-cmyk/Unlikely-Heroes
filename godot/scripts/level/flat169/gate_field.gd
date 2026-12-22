extends RefCounted
## flat169: the force-field gate sheet (level_skyharbor.gd gate()). One shared ShaderMaterial (no instance uniforms): a soft salmon sheet
## with a bright fresnel edge, a hot border band, faint scrolling bands and a slow shimmer, so it has depth and an edge instead of a flat pink pane.
const CODE := """
shader_type spatial;
render_mode blend_mix, cull_disabled, depth_draw_never, unshaded;
void fragment() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 q = fract(UV * vec2(3.0, 2.0));   // a BoxMesh packs its six faces in a 3x2 grid
	float e = min(min(q.x, 1.0 - q.x) * 2.0, min(q.y, 1.0 - q.y) * 2.0);
	float border = 1.0 - smoothstep(0.0, 0.07, e);
	float soft = smoothstep(0.0, 0.22, e);
	float fres = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 2.0);
	float bands = 0.5 + 0.5 * sin((wp.y * 3.2 - TIME * 0.9) * 2.0 + (wp.x + wp.z) * 0.8);
	float cells = step(0.5, fract((wp.x + wp.z) * 1.6)) * step(0.5, fract(wp.y * 1.6 + TIME * 0.05));
	float shimmer = 0.5 + 0.5 * sin(TIME * 1.7 + (wp.x + wp.z) * 2.0);
	vec3 base = vec3(1.0, 0.3, 0.2);
	vec3 hot = vec3(1.0, 0.66, 0.5);
	float body = 0.16 + 0.12 * bands + 0.05 * cells + 0.04 * shimmer;
	vec3 col = mix(base, hot, border * 0.8 + fres * 0.5 + bands * 0.12);
	ALBEDO = col * (0.85 + border * 0.6);
	ALPHA = clamp(body * mix(0.5, 1.0, soft) + border * 0.5 + fres * 0.18, 0.0, 0.8);
}
"""
## gate573 (PC, `--no-gate573` = off): in fragment() VERTEX is seen from the camera, so `wp` above was no place in the world: the
## bands and squares slid over the field and tilted with every turn of the view. Now they stand on the field and only drift by
## themselves, and the squares' edges are one pixel soft and fade out where they get smaller than a pixel.
const FIX := [
	["(MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz", "(INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz"],
	["float cells = step(0.5, fract((wp.x + wp.z) * 1.6)) * step(0.5, fract(wp.y * 1.6 + TIME * 0.05));",
		"""vec2 g_c = vec2((wp.x + wp.z) * 1.6, wp.y * 1.6 + TIME * 0.05); vec2 g_w = max(fwidth(g_c), vec2(1e-4));
	vec2 g_on = clamp((0.25 - abs(fract(g_c) - 0.75)) / g_w + 0.5, 0.0, 1.0);
	float cells = mix(g_on.x * g_on.y, 0.25, smoothstep(0.4, 1.0, max(g_w.x, g_w.y)));"""],
]
static var FIXED: bool = not OS.get_cmdline_user_args().has("--no-gate573") and preload("res://scripts/device.gd").tier() == "pc"
static func code(fixed: bool) -> String:
	var c := CODE
	if fixed: for r: Array in FIX: c = c.replace(r[0], r[1])
	return c
static var _m: ShaderMaterial
static func material() -> ShaderMaterial:
	if _m == null:
		var sh := Shader.new(); sh.code = code(FIXED)
		_m = ShaderMaterial.new(); _m.shader = sh
	return _m
