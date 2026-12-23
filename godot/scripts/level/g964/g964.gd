extends RefCounted
## g964 (`--no-g964` = off; PC only): see-through light shapes that still showed a hard outline from the side.
##  - The goal's gold shaft (systems/wayfinding.gd) was a 10-sided tube, nearly white in the middle, so against the sky
##    only its two sides were seen, as two upright bars. It is round now, gold through the middle and thin at the sides.
##  - Vesk's jet flames (player.gd) were flat-coloured cones. They thin out at the sides and toward the tip. jetfx425's
##    fades (near the lens, on the crosshair) still apply: its values are passed on in follow().
##  - The evacuation ships' engine flames (evac525) were so bright that their soft rim burned out to a solid white cone.
##  - The market's sun shafts (look46) ended in a straight cut at both ends.
## Same places, sizes, colours and timing.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g964") and Device.tier() == "pc" and not Device.lite()

const SHAFT := [
	["smoothstep(0.0, 0.4, rim) * bands", "pow(rim, 3.0) * 1.2 * bands"],
	["smoothstep(0.75, 1.0, rim) * 0.7", "smoothstep(0.8, 1.0, rim) * 0.12"],
	["dot(NORMAL, VIEW)", "dot(normalize(NORMAL), VIEW)"],
]
## evac525's engine flame: [its line, the soft one]. The brightness falls off at the sides before it is cut at white
const ENGINE := [
	["smoothstep(0.0, 0.75, edge);", "edge * edge * edge;"],
	["vec3(1.0, 0.9, 0.7), pow(left, 5.0))", "vec3(1.0, 0.9, 0.7), pow(left, 5.0) * edge * edge)"],
]
const FLAME := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, shadows_disabled, depth_draw_never;
// g964: a jet flame on a cone with its mouth at the top. Thin at the sides and toward the tip.
uniform vec4 color : source_color = vec4(1.0);
uniform float a = 1.0;
uniform float len = 0.5;
uniform vec2 near = vec2(0.0, 0.001);      // metres from the lens: gone, full
varying float t;
void vertex() { t = 0.5 - VERTEX.y / len; }
void fragment() {
	float side = pow(abs(dot(normalize(NORMAL), VIEW)), 1.8);
	float tail = 1.0 - smoothstep(0.5, 1.0, t);
	ALBEDO = color.rgb * 1.3;
	ALPHA = clamp(a * side * tail * smoothstep(near.x, near.y, length(VERTEX)), 0.0, 1.0);
}
"""
static var _flames: Array = []      # [the player's own material, the soft one drawn for it, its mesh, the alpha handed on]
static var _sh: Shader

static func shaft(code: String) -> String:
	if ON:
		for r: Array in SHAFT: code = code.replace(r[0], r[1])
	return code

static func engine(sh: Shader) -> Shader:
	if not ON or sh.code.contains(ENGINE[0][1]): return sh
	for r: Array in ENGINE: sh.code = sh.code.replace(r[0], r[1])
	return sh

## a sun shaft's picture: soft across and, now, along
static func ray(t: GradientTexture2D) -> Texture2D:
	if not ON: return t
	var im := Image.create_empty(32, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		var e := smoothstep(0.0, 0.35, minf(y, 63 - y) / 63.0)
		for x in 32: im.set_pixel(x, y, Color(1, 1, 1, (1.0 - absf(x / 15.5 - 1.0)) * e))
	return ImageTexture.create_from_image(im)

static func segs(n: int) -> int: return 32 if ON else n

## one of Vesk's flame cones: rounder, a little wider (its sides are thin now) and drawn with the soft material
static func flame(mi: MeshInstance3D, own: StandardMaterial3D) -> void:
	if not ON: return
	if _sh == null: _sh = Shader.new(); _sh.code = FLAME
	var c := mi.mesh as CylinderMesh
	c.radial_segments = 24; c.rings = 3; c.cap_top = false; c.cap_bottom = false
	c.top_radius *= 1.3; c.bottom_radius = maxf(c.bottom_radius, 0.01)
	var m := ShaderMaterial.new(); m.shader = _sh
	m.set_shader_parameter("color", own.albedo_color); m.set_shader_parameter("len", c.height)
	mi.material_override = m
	_flames = _flames.filter(func(f: Array) -> bool: return is_instance_valid(f[2]) and f[2] != mi)
	_flames.append([own, m, mi, -1.0])
	follow()

## jetfx425 dims the player's own materials every frame: hand that on
static func follow(all := false) -> void:
	for f: Array in _flames:
		var own: StandardMaterial3D = f[0]; var m: ShaderMaterial = f[1]
		if f[3] == own.albedo_color.a and not all: continue
		f[3] = own.albedo_color.a; m.set_shader_parameter("a", f[3])
		if own.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_DISABLED: m.set_shader_parameter("near", Vector2(own.distance_fade_min_distance, own.distance_fade_max_distance))
