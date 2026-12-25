extends RefCounted
## islet543 (level 1, PC): the rock of the eight floating islets with trees (models/docks/island.glb, 12 to 34 m high:
## three stand right by the Signal Mast, five off the docks) was a handful of big flat faces in one brown. Same models,
## places, sizes and colours: their brown rock now has uneven layers with ledges, upright cracks and grain, in shape as
## well as in colour. Grass, trees, stones and the little waterfall are drawn from the model's own textures as before.
## Worked out in the shader in world metres, and each detail fades out as it nears a pixel, so nothing sparkles.
## `--no-islet543` = the plain rock. fall562: the little waterfalls have falling streaks and fray out at the bottom instead of
## ending in a point (`--no-fall562`).

const Device := preload("res://scripts/device.gd")

const G1123 := preload("res://scripts/level/g1123/g1123.gd")
const O629 := preload("res://scripts/level/o629/o629.gd")

const CODE := """
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 tint : source_color = vec4(1.0);
uniform float rough = 1.0;
uniform float metal = 1.0;
varying vec3 wp;
varying vec3 wn;
varying float my;      // height in the model, -0.95 to 0.95
uniform bool falls = true;

float h3(vec3 p) { p = fract(p * vec3(0.1031, 0.103, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
float n3(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1, 0, 0)), f.x), mix(h3(i + vec3(0, 1, 0)), h3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h3(i + vec3(0, 0, 1)), h3(i + vec3(1, 0, 1)), f.x), mix(h3(i + vec3(0, 1, 1)), h3(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}
// the rock's surface in metres above the model's flat face; tone = which layer, crack = how deep in a joint
float rock(vec3 p, float px, out float tone, out float crack) {
	float warp = n3(p * 0.16) * 3.2 + n3(p * 0.55) * 0.7;
	float y = (p.y + warp) / 1.9;
	float id = floor(y); float s = fract(y);
	// each layer stands out by its own amount and rounds over into the next
	float out0 = h3(vec3(id, 3.0, 7.0)); float out1 = h3(vec3(id + 1.0, 3.0, 7.0));
	float ledge = mix(out0, out1, smoothstep(0.78, 1.0, s)) - 0.25 * (1.0 - smoothstep(0.0, 0.1, min(s, 1.0 - s)));
	tone = mix(h3(vec3(id, 1.0, 5.0)), h3(vec3(id + 1.0, 1.0, 5.0)), smoothstep(0.88, 1.0, s));
	// upright joints that run on through the layers, there in places only
	float j = abs(n3(vec3(p.x * 0.42 + warp * 0.2, p.y * 0.06, p.z * 0.42)) * 2.0 - 1.0);
	crack = (1.0 - smoothstep(0.0, 0.09, j)) * smoothstep(0.42, 0.62, n3(p * 0.23 + 31.0)) * clamp(1.5 - px * 3.0, 0.0, 1.0);
	float grain = n3(p * 2.3) * clamp(1.6 - px * 5.0, 0.0, 1.0) + 0.5 * n3(p * 5.7) * clamp(1.6 - px * 12.0, 0.0, 1.0);
	return ledge * 0.3 * clamp(1.6 - px * 2.0, 0.0, 1.0) - crack * 0.2 + grain * 0.12;
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	my = VERTEX.y;
}

void fragment() {
	vec3 c = texture(albedo_tex, UV).rgb * tint.rgb;
	vec3 orm = texture(orm_tex, UV).rgb;
	ROUGHNESS = orm.g * rough; METALLIC = orm.b * metal;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	float isrock = smoothstep(0.02, 0.09, c.r - c.g) ;
	if (isrock > 0.01) {
		float px = length(fwidth(wp));
		vec3 n = normalize(wn) * (FRONT_FACING ? 1.0 : -1.0);
		vec3 t = normalize(abs(n.y) < 0.95 ? cross(n, vec3(0.0, 1.0, 0.0)) : vec3(1.0, 0.0, 0.0));
		vec3 b = cross(n, t);
		float tone; float crack; float x0; float x1;
		float e = max(0.07, px * 0.75);
		float h = rock(wp, px, tone, crack);
		float hx = rock(wp + t * e, px, x0, x1); float hy = rock(wp + b * e, px, x0, x1);
		vec3 g = t * (hx - h) / e + b * (hy - h) / e;
		vec3 wnn = normalize(n - clamp(g, vec3(-1.1), vec3(1.1)) * 0.6 * isrock);
		NORMAL_MAP = vec3(0.5, 0.5, 1.0); NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(wnn, 0.0)).xyz, isrock));
		float blot = n3(wp * 0.35 + 9.0);
		vec3 r = c * (0.84 + 0.34 * tone) * (0.86 + 0.28 * blot);
		r = mix(r, c * vec3(1.35, 1.45, 1.45) + 0.012, smoothstep(0.78, 0.92, tone) * 0.35);     // now and then a paler bed
		r *= 1.0 - 0.32 * crack;
		r *= 0.9 + 0.4 * clamp(h, 0.0, 0.5);
		c = mix(c, r, isrock);
		ROUGHNESS = mix(ROUGHNESS, 0.95, isrock); METALLIC = mix(METALLIC, 0.0, isrock);
	}
	// fall562: the waterfalls were smooth blue icicles
	float water = falls ? smoothstep(0.12, 0.26, c.b - c.r) * step(c.g - 0.02, c.b) : 0.0;
	if (water > 0.01) {
		float px = length(fwidth(wp));
		float y = wp.y * 0.28 + TIME * 1.7;
		float a = n3(vec3(wp.x * 2.6, y, wp.z * 2.6));
		float b = n3(vec3(wp.x * 6.5, y * 1.6 + 7.0, wp.z * 6.5));
		float st = mix(0.5, a * 0.6 + b * 0.4, clamp(1.7 - px * 2.4, 0.0, 1.0));      // streaks, plain once they are under a pixel
		float low = smoothstep(-0.12, -0.68, my);      // it frays and whitens on the way down
		if (st < low * 0.62 - 0.02) discard;
		vec3 foam = vec3(0.5, 0.68, 0.78);
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
		foam = pow(foam, vec3(2.2));      // a screen colour: only Compatibility takes it as it is
#endif
		vec3 w = mix(c * 0.75, foam, smoothstep(0.4, 0.72, st + low * 0.22) * 0.85);
		c = mix(c, w, water);
		ROUGHNESS = mix(ROUGHNESS, 0.35, water); METALLIC *= 1.0 - water; NORMAL_MAP_DEPTH = mix(1.0, 0.3, water);
	}
	ALBEDO = c;
}
"""
static var _sh: Shader
static var _mats := {}      # source material id -> its shader twin

static func on() -> bool:
	return Device.tier() == "pc" and not OS.get_cmdline_user_args().has("--no-islet543")

## model: a placed models/docks/island.glb
static func dress(model: Node) -> void:
	if model == null or not on(): return
	if _sh == null: _sh = Shader.new(); _sh.code = G1123.turf(O629.rock(CODE))
	var list := model.find_children("*", "MeshInstance3D", true, false)
	if model is MeshInstance3D: list.append(model)
	for mi: MeshInstance3D in list:
		if mi.mesh == null: continue
		for s in mi.mesh.get_surface_count():
			var src := mi.get_active_material(s) as BaseMaterial3D
			if src == null or src.albedo_texture == null: continue
			var id := src.get_instance_id()
			if not _mats.has(id):
				var m := ShaderMaterial.new(); m.shader = _sh
				m.set_shader_parameter("albedo_tex", src.albedo_texture); m.set_shader_parameter("tint", src.albedo_color)
				m.set_shader_parameter("orm_tex", src.roughness_texture); m.set_shader_parameter("normal_tex", src.normal_texture)
				m.set_shader_parameter("rough", src.roughness); m.set_shader_parameter("metal", src.metallic if src.metallic_texture else 0.0)
				m.set_shader_parameter("falls", not OS.get_cmdline_user_args().has("--no-fall562"))
				m.set_meta("src", src)      # keeps the source alive, so its id stays its own
				_mats[id] = m
			mi.set_surface_override_material(s, _mats[id])
		G1123.leaves(mi)      # g1123: leaves on the ball crowns
