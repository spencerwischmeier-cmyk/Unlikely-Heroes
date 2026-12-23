extends RefCounted
## g997 (`--no-g997` = off, PC only): three looks that showed in pictures of the Crew Chief, Yard Gate and mast fights.
##   shell()  the dark outline of an enemy's shot was one flat see-through dark: close to the lens a glass tube with a glowing
##            rod in it. Within 3 m it is now soft at its edge and clears off the lens; from 6 m on it is as it was. The tail
##            (spark516_tail `calm`) is dimmer within 2.6 m when the shot flies past, not when it comes at the lens.
##   ring()   a hit or shield ring near a deck's edge went on past it and hung in the air. Over a drop it now fades out.
##            Only FX.ring's rings: the danger circles (warn_ring) are untouched. A ring in mid-air stays whole.
##   arc()    the spark that jumps between bots was a straight cream bar. Now a thin crooked spark with a soft glow, same time and place.
static var ON: bool = preload("res://scripts/device.gd").tier() == "pc" and not OS.get_cmdline_user_args().has("--no-g997")
const DROP := 2.2      # a ring this high over the floor or lower lies on it
static var _ring_sh: Shader
static var _arc: ShaderMaterial

static func shell() -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = Shader.new()
	m.shader.code = """shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
uniform vec4 color : source_color = vec4(0.1, 0.0, 0.03, 0.55);
void fragment() {
	float mid = clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0);
	float d = length(VERTEX);
	float close = 0.8 * smoothstep(0.05, 0.85, mid) * smoothstep(0.4, 1.8, d);
	ALBEDO = color.rgb;
	ALPHA = mix(close, color.a, smoothstep(3.0, 6.0, d));      // from 6 m on the outline is exactly what it was: it is how a shot reads
}"""
	return m

## `h`: how high over the floor the ring starts, or -1 when no floor is near. The same step for near values: one material each
static func height(at: Node3D, pos: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3(0, 0.1, 0), pos - Vector3(0, DROP, 0), 1)
	var hit := at.get_world_3d().direct_space_state.intersect_ray(q)
	return -1.0 if hit.is_empty() else snappedf(maxf(pos.y - hit.position.y, 0.0), 0.75)

static func ring(color: Color, h: float, streaks: Texture2D) -> ShaderMaterial:
	if _ring_sh == null:
		_ring_sh = Shader.new()
		_ring_sh.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;
uniform vec4 color : source_color;
uniform sampler2D streaks : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
uniform float h = -1.0;      // height over the floor; below 0: in the air, whole
void fragment() {
	ALBEDO = color.rgb * COLOR.rgb;
	ALPHA *= clamp(color.a, 0.0, 1.0) * COLOR.a * texture(streaks, UV).a;
	if (h >= 0.0) {
		float d = textureLod(depth_texture, SCREEN_UV, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		d = d * 2.0 - 1.0;
#endif
		vec4 p = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
		vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
		float below = p.w <= 0.0 ? 1000.0 : dot(VERTEX - p.xyz / p.w, up);      // how far down the thing behind this pixel is
		ALPHA *= 1.0 - smoothstep(h + 0.6, h + 1.6, abs(below));
	}
}"""
	var m := ShaderMaterial.new(); m.shader = _ring_sh
	m.set_shader_parameter("color", color); m.set_shader_parameter("h", h); m.set_shader_parameter("streaks", streaks)
	return m

const WIDE := 5.0      # the capsule is only the room the spark is drawn in
static func arc() -> ShaderMaterial:
	if _arc: return _arc
	_arc = ShaderMaterial.new(); _arc.shader = Shader.new()
	_arc.shader.code = """shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled;
uniform vec3 color : source_color = vec3(1.0, 0.85, 0.45);
varying float along;
varying flat float len;
varying flat vec3 axis;
varying flat float seed;
float h1(float n) { return fract(sin(n * 91.7 + seed) * 4375.5) - 0.5; }
float kinks(float x) { float i = floor(x); return mix(h1(i), h1(i + 1.0), x - i); }      // straight between its corners
void vertex() {
	len = length(MODEL_MATRIX[1].xyz); along = VERTEX.y * len;
	axis = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	seed = fract(dot(MODEL_MATRIX[3].xyz, vec3(3.1, 7.7, 5.3))) * 40.0;
}
void fragment() {
	vec3 side = cross(axis, VIEW);
	float s = dot(normalize(NORMAL), side / max(length(side), 0.05));                  // -1..1 across
	float ends = smoothstep(0.0, 0.3, len * 0.5 - abs(along));                       // starts and lands where the bar did
	float off = abs(s - (kinks(along * 2.6) + 0.5 * kinks(along * 7.0 + 20.0)) * 0.9 * ends);
	float core = 1.0 - smoothstep(0.05, 0.16, off);
	float glow = pow(clamp(1.0 - off, 0.0, 1.0), 3.0) * (1.0 - s * s) * 0.3 * smoothstep(0.1, 0.5, length(side));      // no round puff when seen end on
	ALBEDO = mix(color, vec3(1.0, 0.95, 0.8), core) * 5.0;
	ALPHA = clamp(core * (0.65 + kinks(along * 4.0 + 7.0) * 0.6) + glow, 0.0, 1.0) * smoothstep(0.6, 2.4, length(VERTEX));      // clear of the lens
}"""
	return _arc
