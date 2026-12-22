extends RefCounted
## flag690 (PC only, `--no-flag690` = off): the street flags on the plaza and the docks, and the cloths on the street line
## (life43, life70), hold up close. They were a flat sheet that moved but was lit as if it lay still, so it showed as one
## plain colour, on a bare rod. Now the light follows the folds, the sun shows through, and there is a white edge with
## eyelets at the pole, hems and stitching; the pole has a bolted foot, a collar, a rope down to a cleat and a brass top.
## Same size, colours and places. Two things differ: the flags fly the way the shared wind blows (each used to point its
## own way), and swell with its gusts (wind225).
const P532 := preload("res://scripts/level/plot532/plot532.gd")
const B574 := preload("res://scripts/level/berth574/berth574.gd")
const W225 := preload("res://scripts/level/wind225/wind225.gd")
const L511 := preload("res://scripts/level/lod511/lod511.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-flag690") and preload("res://scripts/device.gd").tier() == "pc"
const SIZE := Vector2(1.3, 0.8)
static var _made := {}

const SHADER := """
shader_type spatial;
render_mode cull_disabled;
%s
uniform vec4 col : source_color = vec4(0.9, 0.3, 0.25, 1.0);
uniform vec4 col2 : source_color = vec4(1.0, 0.95, 0.8, 1.0);
uniform float hang = 0.0;      // 0 = flies from a pole at UV.x 0, 1 = hangs from a line at UV.y 0
uniform vec3 behind = vec3(0.0);      // the shadow's own copy of the cloth is this far down the sunlight
varying float fold;
vec3 cloth(vec2 uv, float ph, float g) {      // where a point of the cloth is, from its place on the flat sheet
	float t = TIME;
	vec3 p = vec3((uv.x - 0.5) * 1.3, (0.5 - uv.y) * 0.8, 0.0);
	if (hang > 0.5) {
		float k = uv.y;
		p.z = (sin(t * 1.7 + ph) * 0.10 + sin(uv.x * 9.0 + ph * 3.0) * 0.045 + sin(uv.x * 4.0 - t * 2.1 + ph) * 0.04) * k * g;
		p.y += (abs(p.z) * 0.3 - sin(uv.x * 3.14159) * 0.02);
		return p;
	}
	float k = uv.x * (1.25 - 0.25 * uv.x);
	float a = uv.x * 7.0 - t * 5.0 + ph + uv.y * 1.1;
	p.z = (sin(a) * 0.12 + sin(a * 1.9 + uv.y * 2.6 + 0.7) * 0.035) * k * (0.55 + 0.45 * g);
	p.z += sin(t * 0.7 + ph) * 0.05 * uv.x;
	p.y += sin(uv.x * 4.0 - t * 3.3 + ph) * 0.035 * k - uv.x * uv.x * 0.16 * clamp(1.35 - g, 0.0, 1.0);
	p.x -= 0.05 * k * (0.6 + 0.4 * cos(a * 2.0));      // the folds take up length
	return p;
}
void vertex() {
	float ph = NODE_POSITION_WORLD.x * 0.7 + NODE_POSITION_WORLD.z * 0.5;
	float g = w225_g(NODE_POSITION_WORLD);
	VERTEX = cloth(UV, ph, g);
	vec3 du = cloth(UV + vec2(0.01, 0.0), ph, g) - VERTEX;
	vec3 dv = cloth(UV + vec2(0.0, 0.01), ph, g) - VERTEX;
	NORMAL = normalize(cross(dv, du) * vec3(1.7, 1.7, 1.0));      // a little steeper than it is, so folds read from the street
	fold = VERTEX.z;
	vec3 b = transpose(mat3(MODEL_MATRIX)) * behind;
	VERTEX += b + vec3(0.0, 0.0, sign(b.z) * length(behind));      // and to the side away from the sun, for when it shines along the cloth
}
void fragment() {
	vec2 m = vec2(UV.x * 1.3, UV.y * 0.8);      // metres on the cloth
	vec3 c = mix(col.rgb, col2.rgb, step(0.62, UV.y) * step(UV.y, 0.8));
	float px = max(fwidth(m.x), fwidth(m.y));
	float near = clamp(0.006 / px, 0.0, 1.0);      // stitches fade out before they could shimmer
	// the seams of the stripe, the hems, and the white band with its eyelets at the pole
	float seam = min(abs(UV.y - 0.62), abs(UV.y - 0.8)) * 0.8;
	float edge = min(min(m.y, 0.8 - m.y), 1.3 - m.x);
	if (hang < 0.5) {
		c = mix(c, vec3(0.86, 0.84, 0.78), smoothstep(px, -px, m.x - 0.055));
		seam = min(seam, abs(m.x - 0.055));
		float eye = length(vec2(m.x - 0.027, min(abs(m.y - 0.05), abs(m.y - 0.75))));
		c = mix(c, vec3(0.45, 0.33, 0.12), smoothstep(0.016 + px, 0.016 - px, eye) * 0.9);
		c = mix(c, vec3(0.03), smoothstep(0.008 + px, 0.008 - px, eye) * near);
	}
	float hem = smoothstep(0.026 + px, 0.026 - px, edge);
	c *= 1.0 - 0.1 * hem;
	float dash = step(0.35, fract((UV.x * 1.3 + UV.y * 0.8) * 70.0));
	float st = smoothstep(0.0025 + px, 0.0025, abs(edge - 0.024)) * dash;
	c *= 1.0 - 0.32 * near * max(st, smoothstep(0.003 + px, 0.003, seam));
	// weave, and a little shade in the valleys
	c *= 1.0 + 0.05 * clamp(1.6 - px * 1000.0, 0.0, 1.0) * (sin(m.x * 900.0) * sin(m.y * 900.0));      // gone before it could beat with the pixels
	c *= 1.0 - 0.22 * smoothstep(0.03, -0.12, fold * (FRONT_FACING ? 1.0 : -1.0));
	ALBEDO = c;
	BACKLIGHT = c * 0.2;
	ROUGHNESS = 0.88;
	SPECULAR = 0.25;
}
"""

## a flag of colour `c`; `hang` = a cloth hanging from a line by its top edge
static func flag(c: Color, hang := false) -> MeshInstance3D:
	W225.ensure()
	if not _made.has("flag"):
		var pm := PlaneMesh.new(); pm.size = SIZE; pm.subdivide_width = 25; pm.subdivide_depth = 11; pm.orientation = PlaneMesh.FACE_Z
		_made.flag = pm
		var sh := Shader.new(); sh.code = SHADER % W225.HELPER; _made.shader = sh
	var k := c.to_html() + str(hang)
	if not _made.has(k):
		var m := ShaderMaterial.new(); m.shader = _made.shader; m.set_shader_parameter("hang", 1.0 if hang else 0.0)
		m.set_shader_parameter("col", c); m.set_shader_parameter("col2", c.lightened(0.7)); _made[k] = m
	var mi := MeshInstance3D.new(); mi.mesh = _made.flag; mi.material_override = _made[k]
	mi.custom_aabb = AABB(Vector3(-0.75, -0.65, -0.3), Vector3(1.5, 1.15, 0.6))
	# Seen edge-on by the sun a thin sheet speckles itself with its own shadow, so a copy a little further down the light
	# casts it instead: it shades the street, never the flag.
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not _made.has("cast" + str(hang)):
		var sm: ShaderMaterial = _made[k].duplicate(); sm.set_shader_parameter("behind", _sunward() * -0.12); _made["cast" + str(hang)] = sm
	var sh2 := MeshInstance3D.new(); sh2.mesh = _made.flag; sh2.material_override = _made["cast" + str(hang)]
	sh2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY; sh2.custom_aabb = mi.custom_aabb.grow(0.12)
	mi.add_child(sh2)
	return mi

## the way from the ground to the sun
static func _sunward() -> Vector3:
	var main = Game.main if is_instance_valid(Game.main) else null
	var sun = main.get("sun") if main else null
	return sun.global_basis.z.normalized() if sun is DirectionalLight3D and sun.is_inside_tree() else Basis.from_euler(Vector3(deg_to_rad(-30), deg_to_rad(150), 0)).z

## a flagpole's turn about its own foot, so that the flag flies downwind
static func yaw() -> float:
	var d := W225.dir()
	return -atan2(d.y, d.x)

static func pole() -> MeshInstance3D:
	if not _made.has("pole"):
		var k := P532.Kit532.new()
		k.turn("w", [[0.052, 0.03], [0.05, 0.4], [0.044, 2.0], [0.036, 3.56], [0.0, 3.56]], Transform3D.IDENTITY, 18)
		k.turn("s", [[0.13, 0.0], [0.13, 0.014], [0.12, 0.022], [0.066, 0.026], [0.062, 0.12], [0.054, 0.13], [0.054, 0.03]], Transform3D.IDENTITY, 20)
		for i in 4: B574._bolt(k, "s", Vector3(cos(TAU * i / 4 + 0.785), 0, sin(TAU * i / 4 + 0.785)) * 0.098 + Vector3(0, 0.022, 0), Vector3.UP, 0.015)
		k.turn("b", [[0.05, 3.53], [0.056, 3.54], [0.056, 3.565], [0.03, 3.58], [0.024, 3.6], [0.0334, 3.5971], [0.0505, 3.6074], [0.0646, 3.6215], [0.0749, 3.6386], [0.0808, 3.6578], [0.0818, 3.6777], [0.0780, 3.6973], [0.0695, 3.7155], [0.0570, 3.7310], [0.0410, 3.7430], [0.0226, 3.7508], [0.0, 3.752]], Transform3D.IDENTITY, 20)
		# the rope: over a small wheel under the top, down the pole's other side, round a cleat
		k.box("s", Vector3(-0.052, 3.48, 0), Vector3(0.035, 0.06, 0.03), 0.006, 1)
		k.tube("r", [Vector3(-0.066, 3.47, 0.01), Vector3(-0.074, 2.3, 0.013), Vector3(-0.07, 1.1, 0.012)], 0.005, 6)
		k.tube("r", [Vector3(-0.066, 3.47, -0.01), Vector3(-0.078, 2.2, -0.015), Vector3(-0.07, 1.05, -0.012)], 0.005, 6)
		k.box("s", Vector3(-0.058, 1.05, 0), Vector3(0.03, 0.03, 0.03), 0.006, 1)
		k.tube("s", [Vector3(-0.076, 1.14, 0), Vector3(-0.076, 1.09, 0), Vector3(-0.074, 1.05, 0), Vector3(-0.076, 1.01, 0), Vector3(-0.076, 0.96, 0)], 0.009, 8)
		for i in 3: k.tube("r", [Vector3(-0.09, 1.09 - i * 0.006, 0.012), Vector3(-0.095, 1.05, -0.012 + i * 0.012), Vector3(-0.09, 1.01 + i * 0.006, -0.012), Vector3(-0.066, 1.0 + i * 0.006, 0.0)], 0.005, 6)
		for y in [2.85, 3.55]:      # the flag's two clips
			k.turn("s", [[0.05, y - 0.012], [0.054, y], [0.05, y + 0.012]] if y < 3.0 else [[0.045, y - 0.012], [0.05, y], [0.045, y + 0.012]], Transform3D.IDENTITY, 14)
		var ms := k.meshes(); var m := ArrayMesh.new()
		var mats := {w = [Color(0.85, 0.85, 0.88), 0.0, 0.45], s = [Color(0.5, 0.51, 0.54), 0.7, 0.42], b = [Color(0.95, 0.72, 0.25), 0.85, 0.28], r = [Color(0.82, 0.76, 0.62), 0.0, 0.9]}
		for n: String in ms:
			var sm := StandardMaterial3D.new(); sm.albedo_color = mats[n][0]; sm.metallic = mats[n][1]; sm.roughness = mats[n][2]
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, (ms[n] as ArrayMesh).surface_get_arrays(0)); m.surface_set_material(m.get_surface_count() - 1, sm)
		_made.pole = L511.far(m)
	var mi := MeshInstance3D.new(); mi.mesh = _made.pole
	return mi
