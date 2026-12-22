extends RefCounted
## g657: a soft contact shade on the wall behind the ivy, the painted windows and the drain pipes, which are too flat or too thin
## for a sun shadow of their own (PC tier only; `--no-g657` = as before). One see-through quad a piece, batched by the builder
## that makes the piece (env361_kit.gd, look46.gd, look64.gd), so it moves, hides and culls with it. The shade is dark right
## at the piece's edge and gone SOFT metres outside it, sits a little low, and fades out between 32 and 45 m.
## No collider, no light, no texture; nothing random, so the dressing around it stays where it was.
const Device := preload("res://scripts/device.gd")
const SOFT := 0.13       # how far the shade reaches past the piece, metres
const LOW := 0.03        # how far below the piece it sits
const OUT := 0.012       # how far off the wall
const CODE := "shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
uniform float dark = 0.4;
uniform float round_ = 0.04;
uniform float soft = 0.13;
varying vec2 at;
varying flat vec2 half_;
varying float near_;
void vertex() {
	half_ = 0.5 * vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	at = VERTEX.xy * 2.0 * half_;
	near_ = 1.0 - smoothstep(32.0, 45.0, distance(CAMERA_POSITION_WORLD, (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz));
	if (near_ <= 0.0) VERTEX = vec3(0.0);
}
void fragment() {
	float r = min(round_, min(half_.x, half_.y) - soft);
	vec2 q = abs(at) - (half_ - soft - r);
	float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
	float a = 1.0 - clamp(d / soft, 0.0, 1.0);
	ALBEDO = vec3(0.02, 0.018, 0.022);
	ALPHA = dark * a * a * near_;
}
"
static var ON := not OS.get_cmdline_user_args().has("--no-g657")
static var _quad: QuadMesh
static var _mats := {}

static func on() -> bool: return ON and Device.tier() == "pc" and not Device.lite()

static func quad() -> Mesh:
	if _quad == null: _quad = QuadMesh.new(); _quad.size = Vector2.ONE; _quad.resource_name = "g657"
	return _quad

## `kind`: "leaf" (clumps overlap, so each one is lighter and round) or "panel"
static func mat(kind: String) -> ShaderMaterial:
	if not _mats.has(kind):
		var m := ShaderMaterial.new()
		if _mats.is_empty(): m.shader = Shader.new(); m.shader.code = CODE
		else: m.shader = (_mats.values()[0] as ShaderMaterial).shader
		m.set_shader_parameter("dark", 0.26 if kind == "leaf" else 0.32)
		m.set_shader_parameter("round_", 0.5 if kind == "leaf" else 0.04)
		m.set_shader_parameter("soft", SOFT)
		m.render_priority = -1       # under the stains and drips painted on the same wall
		_mats[kind] = m
	return _mats[kind]

## the quad behind a piece `w` x `h` whose middle is at `at` on the wall frame `T` (+z out of the wall, +y up), turned by `roll`
static func behind(T: Transform3D, at: Vector3, w: float, h: float, roll := 0.0) -> Transform3D:
	return T * Transform3D(Basis(Vector3(0, 0, 1), roll) * Basis.from_scale(Vector3(w + SOFT * 2.0, h + SOFT * 2.0, 1.0)), at + Vector3(0, -LOW, OUT))

## true when the wall runs on, level, behind the whole shade: past a wall's edge it would hang in the air. `ray` is the builder's own.
static func wall_behind(ray: Callable, T: Transform3D, at: Vector3, w: float, h: float) -> bool:
	for s: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, 1)]:
		var p := at + Vector3(s.x * (w * 0.5 + SOFT * 0.8), s.y * (h * 0.5 + SOFT * 0.5), 0)
		var hit: Dictionary = ray.call(T * (p + Vector3(0, 0, 0.3)), T * (p - Vector3(0, 0, 0.3)))
		if hit.is_empty() or absf((T.affine_inverse() * (hit.position as Vector3)).z - at.z) > 0.05: return false
	return true
