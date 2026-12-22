extends Node
## w651 (2026-12-22): cloud shadows drift over the far view (PC). The sky has moving clouds (sky429, atmos495), but the far city
## under them was lit the same all day. Now soft shadows, 100-250 m across, pass downwind on wind225's wind over the far
## districts, the city towers, the cloud banks and the cloud floor. They are laid out along the sun, so a shadow's edge
## climbs a tower at the slope the light falls. The islands Vesk walks on are not touched, nor are the sun, the sky, the fog
## or the grade: a shadow only takes a share off the surface's own colour, and lit windows stay lit.
## Nothing new is drawn for most of it: a few lines are added to the text of the shaders the far view already uses, before the
## first frame, so nothing is compiled twice in play. env402's houses keep their own materials (img495/img497 swap those) and get
## a thin multiply pass instead. One global `w651` (vec4) carries the drift; one write a frame.
## `--no-w651` = off; `--w651-log` = what was changed; (dev) `--w651-at=<s>` starts the drift at that second.
const Device := preload("res://scripts/device.gd")
const F := preload("res://scripts/level/flake265/flake265.gd")
const W225 := preload("res://scripts/level/wind225/wind225.gd")
const PARAM := &"w651"
const CELL := 170.0        # metres to a cell of the pattern
const SPEED := 8.0         # metres a second

const DECL := """
global uniform vec4 w651;      // w651: xy = how far the cloud shadows have drifted (cells), zw = metres along the ground a metre of height is worth in sunlight
float w651_h(vec2 p) { return fract(sin(dot(p, vec2(41.7, 289.3))) * 23421.631); }
float w651_n(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(w651_h(i), w651_h(i + vec2(1.0, 0.0)), u.x), mix(w651_h(i + vec2(0.0, 1.0)), w651_h(i + vec2(1.0, 1.0)), u.x), u.y);
}
vec3 w651_shade(vec3 w, float k) {
	if (w651.z > 1000.0) return vec3(1.0);      // (dev) no shadows
	vec2 p = (w.xz - w.y * w651.zw) / 170.0 - w651.xy;
	float m = smoothstep(0.55, 0.67, w651_n(p) * 0.68 + w651_n(p * 2.3 + 7.0) * 0.32);
	m *= 1.0 - smoothstep(95.0, 120.0, w.y);      // the clouds that cast them are not in shadow themselves
	return mix(vec3(1.0 + 0.05 * k), vec3(0.42, 0.54, 0.8), m * k);      // the sunny gaps a touch brighter, so the whole view is not darker
}
"""
const OVER := """
shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, fog_disabled, shadows_disabled;
void fragment() { ALBEDO = vec3(1.0); }
"""
const TOWER := """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 paint : source_color = vec4(1.0);
uniform sampler2D colour : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D surface : hint_default_white, filter_linear_mipmap, repeat_enable;      // glTF: g = roughness, b = metal
uniform sampler2D bumps : hint_roughness_normal, filter_linear_mipmap, repeat_enable;
uniform vec3 strength = vec3(1.0);      // of the normal map, roughness, metal
void fragment() {
	ALBEDO = texture(colour, UV).rgb * paint.rgb;
	vec4 s = texture(surface, UV);
	ROUGHNESS = s.g * strength.y;
	METALLIC = s.b * strength.z;
	NORMAL_MAP = texture(bumps, UV).rgb;
	NORMAL_MAP_DEPTH = strength.x;
}
"""

var L
var log_on := OS.get_cmdline_user_args().has("--w651-log")
var stats := { shaders = [], towers = 0, houses = 0 }
var shown := true
var _t := 40.0
var _dir := Vector2(0, 1)
var _slope := Vector2.ZERO
static var _reg := false

static func on() -> bool:
	return not OS.get_cmdline_user_args().has("--no-w651") and Device.tier() == "pc"

## (dev) atmos495_shots.gd's pair: moves the shadows away or back
func set_shown(v: bool) -> void:
	shown = v; _write()

## the shader's text with the shadow added at the end of fragment(); "" if it has no such place
static func patch(code: String, k: float) -> String:
	if code.contains("w651_shade"): return code
	var head := code.find("render_mode")
	head = code.find(";", head if head >= 0 else code.find("shader_type"))
	var at := code.find("void fragment()")
	if head < 0 or at < head: return ""
	var depth := 0
	for i in range(code.find("{", at), code.length()):
		if code[i] == "{": depth += 1
		elif code[i] == "}":
			depth -= 1
			if depth == 0:
				return code.left(head + 1) + DECL + code.substr(head + 1, i - head - 1) + "\n	ALBEDO *= w651_shade((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, %.2f);\n" % k + code.substr(i)
	return ""

func _ready() -> void:
	set_process(false)
	if not on():
		queue_free(); return
	process_priority = 236
	for a in OS.get_cmdline_user_args(): if a.begins_with("--w651-at="): _t = float(a.get_slice("=", 1))
	if W225.dir().length() > 0.01: _dir = W225.dir().normalized()
	if not _reg:
		_reg = true
		RenderingServer.global_shader_parameter_add(PARAM, RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4.ZERO)
	var sun = Game.main.get("sun") if Game.main else null
	var to_sun: Vector3 = (sun as DirectionalLight3D).global_basis.z if sun is DirectionalLight3D else Basis.from_euler(Vector3(deg_to_rad(-30), deg_to_rad(150), 0)).z
	_slope = Vector2(to_sun.x, to_sun.z) / maxf(to_sun.y, 0.2)
	_write()
	_apply.call_deferred()      # when the whole level is up (the cloud floor is built after this file)
	_houses()
	set_process(true)

func _process(dt: float) -> void:
	_t += dt
	_write()

func _write() -> void:
	var d := _dir * _t * SPEED / CELL
	RenderingServer.global_shader_parameter_set(PARAM, Vector4(d.x, d.y, _slope.x, _slope.y) if shown else Vector4(0, 0, 1e4, 0))

# what the far view is drawn with: [a line of the shader's text, how dark its shadows are, what it is]
const SHADERS := [
	["uniform bool billboards", 0.95, "towers"],
	["uniform vec3 paint : source_color = vec3(0.6, 0.85, 1.0);", 0.95, "domes"],
	["uniform bool tower = false;", 0.95, "decks"],
	["uniform vec2 wind = vec2(0.004, 0.0015);", 0.6, "cloud layers"],
	["uniform float far_fade = 2900.0;", 0.6, "cloud floor"],
	["// camera-facing billboard that keeps the instance scale", 0.5, "cloud banks"],
]

func _apply() -> void:
	var seen := {}
	for host in ["SkyWorld", "Below84"]:
		var n := (L as Node).find_child(host, false, false)
		if n == null: continue
		for g in n.find_children("*", "GeometryInstance3D", true, false):
			var m = (g as GeometryInstance3D).material_override
			if m is ShaderMaterial and (m as ShaderMaterial).shader: _shader((m as ShaderMaterial).shader, seen)
	_tower()

func _shader(sh: Shader, seen: Dictionary) -> void:
	if seen.has(sh.get_instance_id()): return
	seen[sh.get_instance_id()] = true
	for s in SHADERS:
		if not sh.code.contains(s[0]): continue
		var code := patch(sh.code, s[1])
		if code != "": sh.code = code; stats.shaders.append(s[2])
		return

## the districts' tall towers are one model with the engine's own material, whose text can't be added to: the same thing
## written out (colour, metal, roughness and normal maps, two-sided), with the shadow
func _tower() -> void:
	var p := "res://models/docks/sky_tower.glb"
	if not ResourceLoader.exists(p): return
	var n: Node = (load(p) as PackedScene).instantiate()
	for g: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for i in g.mesh.get_surface_count():
			var m := g.mesh.surface_get_material(i) as StandardMaterial3D
			if m == null: continue                    # (done before: the model is kept between loads)
			if m.emission_enabled or m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or m.metallic_texture != m.roughness_texture or not m.normal_enabled: continue
			var sh := Shader.new(); sh.code = patch(TOWER, 0.95)
			var c := ShaderMaterial.new(); c.shader = sh
			c.set_shader_parameter("paint", m.albedo_color); c.set_shader_parameter("colour", m.albedo_texture)
			c.set_shader_parameter("surface", m.metallic_texture); c.set_shader_parameter("bumps", m.normal_texture)
			c.set_shader_parameter("strength", Vector3(m.normal_scale, m.roughness, m.metallic))
			g.mesh.surface_set_material(i, c)
			stats.towers += 1
	n.free()

## env402's houses and trees, built a little later: a multiply pass over each batch
func _houses() -> void:
	for i in 20:
		if not await F.frame(self, true): return
	var sw := (L as Node).find_child("SkyWorld", false, false)
	var host := sw.find_child("Env402_sky", false, false) if sw else null
	if host == null: return
	var sh := Shader.new(); sh.code = patch(OVER, 0.85)
	var m := ShaderMaterial.new(); m.shader = sh
	for g in host.get_children():
		if g is GeometryInstance3D and (g as GeometryInstance3D).material_overlay == null: g.material_overlay = m; stats.houses += 1
	if log_on: print("[w651] ", stats)
