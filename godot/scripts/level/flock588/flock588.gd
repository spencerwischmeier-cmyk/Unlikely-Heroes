extends RefCounted
## flock588 (level 1, PC): the six flocks wheeling over the level (docks/sky.gd _birds) were three flat black triangles a
## bird that flapped stiffly at one beat without a stop. Same flocks, paths, sizes, counts and colour; now a rounded body with
## head and tail fan, wings with a shoulder and a wrist (the outer half follows the inner one), and each bird glides for a
## while between bursts of beats. Far birds never get thinner than about a pixel, so they stop blinking.
## g631: a wing seen edge-on had no thickness at all, so past 80 m or so a flock faded to a few specks. Its front and back edge now
## stay most of a pixel apart on screen (`--no-g631`).
## air499 adds each bird's own drift and bank by matching the end of vertex() (its FAR_588): change both together.
## About 90 triangles a bird, one draw a flock as before, all motion in the shader. `--no-flock588` = the triangles.

const Device := preload("res://scripts/device.gd")

const CODE := """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 col : source_color = vec3(0.16, 0.15, 0.17);
varying float shade;
uniform float g631 = 1.0;

void vertex() {
	// UV.x: how far out on the wing (0 body, 0.45 wrist, 1 tip); UV.y: 1 on a wing
	float ph = INSTANCE_CUSTOM.x * TAU;
	float beat = TIME * (8.0 + INSTANCE_CUSTOM.y * 3.5) + ph;
	float slow = sin(TIME * (0.45 + INSTANCE_CUSTOM.y * 0.25) + ph * 3.0) + 0.45 * sin(TIME * 1.13 + ph * 5.0);
	float go = smoothstep(-0.35, 0.15, slow);      // 1 beating, 0 gliding
	float amp = mix(0.06, 1.0, go);
	float inner = min(UV.x, 0.45) * 0.75;
	float outer = max(UV.x - 0.45, 0.0) * 0.75;
	float a1 = sin(beat) * 0.62 * amp + 0.16;                                   // shoulder angle
	float a2 = a1 + (sin(beat - 1.1) * 0.62 - 0.12) * amp - 0.2 * (1.0 - go);   // the hand lags, and droops in a glide
	if (UV.y > 0.5) {
		float s = sign(VERTEX.x);
		VERTEX.x = s * (0.04 + cos(a1) * inner + cos(a2) * outer);
		VERTEX.y += sin(a1) * inner + sin(a2) * outer;
		VERTEX.z -= outer * 0.35 * max(cos(beat), 0.0) * amp;                   // tips swept back on the way up
		NORMAL = normalize(vec3(-s * sin(UV.x > 0.45 ? a2 : a1), 1.0, 0.0));
	}
	// about a pixel thick at least
	float d = length((MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz);
	float px = 2.0 * d / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	VERTEX.yz *= vec2(1.0, clamp(px * 1.3 / 0.2, 1.0, 1.7));
	// g631. UV2.y: half the chord here, + on the front edge, - on the back edge; high: how much of the chord shows on screen, upwards
	vec3 to = normalize((MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz);
	vec3 along = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz;
	float size = length(along);
	float high = (along - to * dot(along, to)).y;
	VERTEX.y += g631 * sign(UV2.y) * (high < 0.0 ? -1.0 : 1.0) * max(px * 0.35 - abs(UV2.y * high), 0.0) / size;
	VERTEX.y -= sin(beat) * 0.05 * amp;                                         // the body rides against the beat
	VERTEX.y += sin(TIME * 0.7 + ph) * 0.6;
	shade = UV2.x;
}

void fragment() {
	ALBEDO = col * shade;
	ROUGHNESS = 0.9;
}
"""

static func on() -> bool:
	return Device.tier() == "pc" and not OS.get_cmdline_user_args().has("--no-flock588")

static func material() -> ShaderMaterial:
	var sh := Shader.new(); sh.code = CODE
	var m := ShaderMaterial.new(); m.shader = sh
	m.set_shader_parameter("g631", 0.0 if OS.get_cmdline_user_args().has("--no-g631") else 1.0)
	return m

static func _v(st: SurfaceTool, p: Vector3, n: Vector3, uv: Vector2, shade: float, edge := 0.0) -> void:
	st.set_normal(n); st.set_uv(uv); st.set_uv2(Vector2(shade, edge)); st.add_vertex(p)

## Nose along +z like the old one, 1.5 m from tip to tip.
static func mesh() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# body: [z, half width, half height, centre y] from beak to rump
	var rings := [[0.40, 0.0, 0.0, 0.0], [0.34, 0.016, 0.016, 0.004], [0.29, 0.036, 0.04, 0.012], [0.23, 0.036, 0.04, 0.008], [0.12, 0.062, 0.06, 0.0], [-0.04, 0.058, 0.054, 0.0], [-0.2, 0.024, 0.02, 0.008], [-0.26, 0.012, 0.006, 0.01]]
	for j in rings.size() - 1:
		for i in 6:
			var q := []; var ns := []
			for c in [[j, i], [j, i + 1], [j + 1, i + 1], [j + 1, i]]:
				var r: Array = rings[c[0]]; var a: float = TAU * c[1] / 6.0
				ns.append(Vector3(cos(a), sin(a), 0)); q.append(Vector3(cos(a) * r[1], sin(a) * r[2] + r[3], r[0]))
			for t in ([0, 1, 2, 0, 2, 3] if j > 0 else [0, 2, 3]):
				_v(st, q[t], ns[t], Vector2.ZERO, 1.0 if ns[t].y > -0.3 else 1.5)      # paler belly
	# tail fan
	for s in [-1.0, 1.0]:
		var tail := [Vector3(0, 0.012, -0.16), Vector3(s * 0.085, 0.008, -0.40), Vector3(0, 0.012, -0.37)]
		for i in ([0, 2, 1] if s > 0.0 else [0, 1, 2]): _v(st, tail[i], Vector3.UP, Vector2.ZERO, 0.9)
	# wings: [how far out, front edge z, back edge z]
	var ws := [[0.0, 0.13, -0.11], [0.2, 0.17, -0.10], [0.45, 0.19, -0.07], [0.7, 0.10, -0.10], [0.88, -0.01, -0.14], [1.0, -0.15, -0.17]]
	for s in [-1.0, 1.0]:
		for j in ws.size() - 1:
			var a: Array = ws[j]; var b: Array = ws[j + 1]
			var sa := lerpf(1.1, 0.75, a[0]); var sb := lerpf(1.1, 0.75, b[0])
			var p := [[a[0], a[1], sa], [b[0], b[1], sb], [b[0], b[2], sb], [a[0], a[2], sa]]
			for t in ([0, 2, 1, 0, 3, 2] if s > 0.0 else [0, 1, 2, 0, 2, 3]):      # both wings face up
				_v(st, Vector3(s * (0.04 + p[t][0] * 0.75), 0.02, p[t][1]), Vector3.UP, Vector2(p[t][0], 1.0), p[t][2], ((a[1] - a[2]) if t == 0 or t == 3 else (b[1] - b[2])) * (0.5 if t < 2 else -0.5))
	return st.commit()
