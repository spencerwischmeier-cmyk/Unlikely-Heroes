extends RefCounted
## g903 (2026-12-23, PC only, `--no-g903` = off): Lucky Washers up close. The ring glowed as strongly as its gold is bright, on
## every side alike, so from a few metres it was one flat yellow shape without its stamped edge or bore. Its glow now goes by the
## distance: from FAR on it is what it was (a washer is as easy to spot), and nearer it falls to NEAR of it, so the sun, the sky and
## its own lamp draw the ring. The lamp, the sparkle, the size and the pick-up are untouched.
const P505 := preload("res://scripts/level/pick505/pick505.gd")
static var ON: bool = P505.ON and not OS.get_cmdline_user_args().has("--no-g903")
const CODE := "shader_type spatial;
uniform vec3 gold : source_color;
uniform vec3 glow : source_color;
uniform float rough;
uniform float energy;
uniform float near_k;
uniform float near_m;
uniform float far_m;
varying float k;
void vertex() { k = mix(near_k, 1.0, smoothstep(near_m, far_m, length((MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz))); }
void fragment() { ALBEDO = gold; METALLIC = 1.0; ROUGHNESS = mix(rough + 0.12, rough, k); EMISSION = glow * energy * k; }
"
static var _mat: ShaderMaterial = null

## the look of `was` (collectibles.gd's washer_mat), with the glow by distance
static func gold(was: StandardMaterial3D) -> Material:
	if not ON: return was
	if _mat == null:
		var sh := Shader.new(); sh.code = CODE
		_mat = ShaderMaterial.new(); _mat.shader = sh
		_mat.set_shader_parameter("gold", was.albedo_color); _mat.set_shader_parameter("glow", was.emission)
		_mat.set_shader_parameter("rough", was.roughness); _mat.set_shader_parameter("energy", was.emission_energy_multiplier)
		_mat.set_shader_parameter("near_k", 0.12); _mat.set_shader_parameter("near_m", 4.0); _mat.set_shader_parameter("far_m", 14.0)
	return _mat
