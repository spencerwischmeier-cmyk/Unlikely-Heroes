extends RefCounted
## Shared, cached shader materials for the look47 pass (Mast, turbine piers, sky routes). Everything here is
## shader-driven so it costs nothing on the CPU: weathered painted steel with hazard stripes and grating,
## swaying cables, blinking aviation lamps, drifting mist. No instance uniforms (one ShaderMaterial per kind).

const STEEL := """
shader_type spatial;
uniform vec3 base : source_color = vec3(0.3, 0.34, 0.38);
uniform vec3 stripe : source_color = vec3(0.95, 0.74, 0.12);
uniform vec3 stripe2 : source_color = vec3(0.08, 0.08, 0.09);
uniform float stripes = 0.0;       // 1 = hazard stripes
uniform float grate = 0.0;         // 1 = grating (cut-out holes)
uniform float rust = 0.5;
uniform float metal = 0.35;
varying vec3 wp;
varying vec3 wn;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	float h = wp.x + wp.z;
	vec3 c = base;
	// weathering: vertical rust streaks, flaky grime, edge-ish wear
	float streak = noise(vec2(h * 1.7, wp.y * 0.18));
	float grime = noise(vec2(h, wp.y) * 2.3);
	float r = smoothstep(0.55, 0.9, streak * 0.7 + grime * 0.45) * rust;
	if (stripes > 0.5) {
		float s = fract((h + wp.y) * 0.9);
		c = s < 0.5 ? stripe : stripe2;
	}
	c = mix(c, vec3(0.42, 0.2, 0.1), r);
	c *= 0.82 + 0.3 * grime;
	if (grate > 0.5) {
		vec2 g = fract(vec2(h, wp.y) * 3.2);
		if (g.x > 0.2 && g.x < 0.85 && g.y > 0.2 && g.y < 0.85) discard;
	}
	ALBEDO = c;
	ROUGHNESS = mix(0.5, 0.92, r + grime * 0.2);
	METALLIC = metal * (1.0 - r);
}
"""

const CABLE := """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 col : source_color = vec3(0.1, 0.11, 0.13);
uniform float amp = 0.12;
void vertex() {
	// UV.x = 0..1 along the cable, UV.y = a per-cable phase; the middle swings most
	float w = sin(UV.x * 3.14159);
	float ph = UV.y * 6.28;
	VERTEX.x += sin(TIME * 0.9 + ph) * amp * w;
	VERTEX.z += cos(TIME * 0.7 + ph * 1.3) * amp * w;
	VERTEX.y += sin(TIME * 1.3 + ph) * amp * 0.25 * w;
}
void fragment() { ALBEDO = col; ROUGHNESS = 0.6; METALLIC = 0.3; }
"""

const BLINK := """
shader_type spatial;
render_mode unshaded, cull_back;
uniform vec3 col : source_color = vec3(1.0, 0.18, 0.1);
uniform float period = 1.6;
varying float on;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float ph = fract(TIME / period + (w.x * 0.37 + w.z * 0.21) * 0.1);
	on = smoothstep(0.0, 0.06, ph) * (1.0 - smoothstep(0.16, 0.3, ph));
}
void fragment() { ALBEDO = mix(col * 0.22, col * 1.6, on); }
"""

const MIST := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix, fog_disabled;
uniform vec3 tint : source_color = vec3(0.86, 0.9, 1.0);
uniform float opacity = 0.5;
uniform float radius = 40.0;
varying vec3 wp;
varying vec2 lp;
float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; lp = VERTEX.xz / radius; }
void fragment() {
	vec2 p = wp.xz * 0.045 + vec2(TIME * 0.012, TIME * 0.006);
	float n = noise(p) * 0.6 + noise(p * 2.3 + 5.0) * 0.4;
	float edge = 1.0 - smoothstep(0.35, 1.0, length(lp));
	float d = length(wp - CAMERA_POSITION_WORLD);
	ALBEDO = tint;
	ALPHA = opacity * smoothstep(0.3, 0.75, n) * edge * smoothstep(3.0, 14.0, d);
}
"""

static var _cache := {}

static func _sm(code: String, key: String) -> ShaderMaterial:
	if _cache.has(key): return _cache[key]
	var sh: Shader = preload("res://scripts/level/o618/once618.gd").of(code)   # o618: one object a text
	preload("res://scripts/level/img499/img499.gd").patch(sh)   # img499: smooth stripe edges
	var m := ShaderMaterial.new(); m.shader = sh
	_cache[key] = m
	return m

## kinds: steel, dark, haz (yellow/black), red (red/white aviation), teal, grate, rusty
static func steel(kind: String) -> ShaderMaterial:
	var key := "steel_" + kind
	if _cache.has(key): return _cache[key]
	var m := _sm(STEEL, key)
	var st := {"steel": [Color(0.34, 0.38, 0.42), 0.0, 0.0, 0.5], "dark": [Color(0.16, 0.17, 0.2), 0.0, 0.0, 0.35],
		"haz": [Color(0.95, 0.74, 0.12), 1.0, 0.0, 0.3], "red": [Color(0.9, 0.2, 0.12), 0.0, 0.0, 0.25],
		"teal": [Color(0.22, 0.5, 0.54), 0.0, 0.0, 0.55], "grate": [Color(0.46, 0.5, 0.54), 0.0, 1.0, 0.2],
		"rusty": [Color(0.4, 0.3, 0.24), 0.0, 0.0, 1.0], "cream": [Color(0.9, 0.87, 0.78), 0.0, 0.0, 0.35]}
	var s: Array = st.get(kind, st.steel)
	m.set_shader_parameter("base", s[0]); m.set_shader_parameter("stripes", s[1])
	m.set_shader_parameter("grate", s[2]); m.set_shader_parameter("rust", s[3])
	return m

## red/white aviation stripes (same shader as hazard but red over white)
static func aviation() -> ShaderMaterial:
	var m := _sm(STEEL, "steel_avi")
	m.set_shader_parameter("base", Color(0.9, 0.9, 0.88)); m.set_shader_parameter("stripe", Color(0.88, 0.2, 0.13))
	m.set_shader_parameter("stripe2", Color(0.93, 0.92, 0.88))
	m.set_shader_parameter("stripes", 1.0); m.set_shader_parameter("rust", 0.25)
	return m

static func cable(amp := 0.12) -> ShaderMaterial:
	var m := _sm(CABLE, "cable_%.2f" % amp); m.set_shader_parameter("amp", amp); return m

static func blink(col := Color(1.0, 0.18, 0.1), period := 1.6) -> ShaderMaterial:
	var m := _sm(BLINK, "blink_%s_%.1f" % [col.to_html(false), period])
	m.set_shader_parameter("col", col); m.set_shader_parameter("period", period); return m

static func mist(radius: float, opacity := 0.5) -> ShaderMaterial:
	var m := _sm(MIST, "mist_%d_%.2f" % [int(radius), opacity])
	m.set_shader_parameter("radius", radius); m.set_shader_parameter("opacity", opacity); return m
