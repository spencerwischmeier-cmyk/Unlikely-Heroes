extends RefCounted
## w691's three small meshes and the one shader they share: a bay of washing line, a turbine vent and a flag on its staff.
## Seen from 110-300 m, so the cloth is a little large and the shapes plain. All movement is in the shader, on the shared wind
## (wind225's w225_g: the same gust band that rolls over the islands). Up is +Y.
## UV = (what a face is, how far along the cloth 0..1), UV2 = (radius of a rod or phase of a cloth, which colour).

const W225 := preload("res://scripts/level/wind225/wind225.gd")
const W651 := preload("res://scripts/level/w651/w651.gd")
const Once := preload("res://scripts/level/o618/once618.gd")

enum { ROD, WASH, FLAG, SPIN }
const BAY := 2.6          # metres of line one bay covers
const DROP := 1.6         # the longest piece of washing
const FLY := 3.0          # length of a flag
const STAFF := 4.6
const POLE := 5.5         # a line's pole over the deck

const HEAD := """
shader_type spatial;
render_mode cull_disabled;
"""
const BODY := """
// COLOR = the first colour of the piece, INSTANCE_CUSTOM = (its second colour, phase 0..1; below 0 = this bay has the pole at its end)
varying flat vec3 tint;
varying flat float cloth;

vec3 lit_from(vec3 c) {      // screen colours to light: only Compatibility takes them as they are
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
#else
	return c;
#endif
}

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	float g = w225_g(o);                                  // about 0.7 (lull) .. 1.3 (gust)
	float gust = clamp((g - 0.7) / 0.55, 0.0, 1.0);
	float ph = abs(INSTANCE_CUSTOM.a) * 6.2832 + UV2.x;
	int k = int(UV.x + 0.5);
	tint = UV2.y < 0.5 ? COLOR.rgb : (UV2.y < 1.5 ? INSTANCE_CUSTOM.rgb : (UV2.y < 2.5 ? vec3(0.24, 0.23, 0.23) : vec3(0.66, 0.68, 0.7)));
	cloth = 0.0;
	if (k == 0) {                                         // a rod: never thinner than 0.7 of a pixel, so it doesn't break into dots
		float px = 2.0 * -(VIEW_MATRIX * vec4(o, 1.0)).z / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
		VERTEX += NORMAL * max(0.35 * px - UV2.x, 0.0);
		if (UV.y > 0.5 && INSTANCE_CUSTOM.a >= 0.0) VERTEX = vec3(0.0);
	} else if (k == 1) {                                  // washing: swings about the line downwind, its hem trailing
		cloth = 1.0;
		float s = UV.y;
		float across = dot(normalize(MODEL_MATRIX[2].xyz), vec3(wind225.x, 0.0, wind225.y));
		float th = across * (0.12 + 0.55 * gust) + (0.07 + 0.09 * gust) * sin(TIME * 1.9 + ph);
		th += s * 0.22 * (0.4 + gust) * sin(TIME * 2.7 + ph - s * 2.2 + VERTEX.x * 1.4);
		float d = -VERTEX.y;
		VERTEX.y = -d * cos(th);
		VERTEX.z += d * sin(th);
		NORMAL = normalize(vec3(0.25 * s * cos(TIME * 2.7 + ph + VERTEX.x * 1.4), sin(th), cos(th)));
	} else if (k == 2) {                                  // a flag: +Z is downwind; droops in a lull, stands out in a gust
		cloth = 1.0;
		float s = UV.y;
		float len = VERTEX.z;
		float droop = mix(1.0, 0.1, gust) * (0.45 + 0.55 * s);
		float t = s * 6.5 - TIME * 5.2 - g * 3.0 + ph;
		float amp = (0.16 + 0.2 * gust) * s;
		float veer = 0.38 * sin(TIME * 0.43 + ph);
		float side = amp * sin(t) + len * veer;
		VERTEX = vec3(side, VERTEX.y - len * sin(droop), len * cos(droop));
		float slope = amp * 6.5 * cos(t) / 3.0 + veer;
		NORMAL = normalize(vec3(1.0, 0.0, -slope));
	} else {                                              // a turbine vent: turns faster in a gust (the integral of the gust band)
		float a = TIME * (1.5 + 0.7 * abs(INSTANCE_CUSTOM.a)) + ph + 1.6 * cos((dot(o.xz, wind225.xy) - TIME * 6.0) * 0.075);
		float c = cos(a); float n = sin(a);
		mat3 r = mat3(vec3(c, 0.0, -n), vec3(0.0, 1.0, 0.0), vec3(n, 0.0, c));
		VERTEX = r * VERTEX; NORMAL = r * NORMAL;
	}
}

void fragment() {
	ALBEDO = lit_from(tint);
	ROUGHNESS = mix(0.55, 0.95, cloth);
	METALLIC = 0.0;
}
"""

static var _mat: ShaderMaterial

static func material() -> ShaderMaterial:
	if _mat == null:
		var code := HEAD + W225.HELPER + BODY
		_mat = ShaderMaterial.new(); _mat.shader = Once.of(W651.patch(code, 0.95) if W651.on() else code)      # w651: the cloud shadows fall on them too
	return _mat

static func _v(st: SurfaceTool, p: Vector3, n: Vector3, what: int, s: float, uv2: Vector2) -> void:
	st.set_uv(Vector2(what, s)); st.set_uv2(uv2); st.set_normal(n); st.add_vertex(p)

static func _rod(st: SurfaceTool, a: Vector3, b: Vector3, r: float, col := 2.0, s := 0.0) -> void:
	var d := (b - a).normalized()
	var u := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized(); var w := d.cross(u)
	for i in 4:
		var n0 := u * cos(TAU * i / 4.0) + w * sin(TAU * i / 4.0); var n1 := u * cos(TAU * (i + 1) / 4.0) + w * sin(TAU * (i + 1) / 4.0)
		for q in [[a, n0], [b, n0], [b, n1], [a, n0], [b, n1], [a, n1]]:
			_v(st, (q[0] as Vector3) + (q[1] as Vector3) * r, q[1], ROD, s, Vector2(r, col))

## a hanging piece from x0 to x1 (at the line) and y0 down to y1, cut into rows so it can bend
static func _cloth(st: SurfaceTool, x0: float, x1: float, y0: float, y1: float, rows: int, ph: float, col: float) -> void:
	for j in rows:
		var a := lerpf(y0, y1, float(j) / rows); var b := lerpf(y0, y1, float(j + 1) / rows)
		for q in [[x0, a], [x1, a], [x1, b], [x0, a], [x1, b], [x0, b]]:
			_v(st, Vector3(q[0], q[1], 0), Vector3.BACK, WASH, -float(q[1]) / DROP, Vector2(ph, col))

## One bay of a washing line along +X from the origin: the line, a sheet in the first colour and a shirt in the second.
static func bay() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_rod(st, Vector3.ZERO, Vector3(BAY, 0, 0), 0.025)
	_rod(st, Vector3(BAY, -POLE - 0.4, 0), Vector3(BAY, 0.25, 0), 0.09, 2.0, 1.0)      # shown on the bays that end at a pole
	_cloth(st, 0.15, 1.3, 0.0, -DROP, 4, 0.0, 0.0)
	_cloth(st, 1.68, 2.32, 0.0, -1.05, 3, 1.7, 1.0)      # the shirt's body and its two sleeves
	_cloth(st, 1.46, 1.68, 0.0, -0.45, 1, 1.7, 1.0)
	_cloth(st, 2.32, 2.54, 0.0, -0.45, 1, 1.7, 1.0)
	return st.commit()

## A flag in two bands on a staff with a ball on top; the foot of the staff is at the origin.
static func flag() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_rod(st, Vector3.ZERO, Vector3(0, STAFF, 0), 0.05)
	_lathe(st, [[0.0, STAFF - 0.08], [0.13, STAFF + 0.02], [0.13, STAFF + 0.12], [0.0, STAFF + 0.22]], ROD, 6, func(_i): return 3.0, 0.13)
	const N := 9
	for j in N:
		var s0 := float(j) / N; var s1 := float(j + 1) / N
		for band in 2:
			var h0 := 0.85 * (1.0 - 0.3 * s0); var h1 := 0.85 * (1.0 - 0.3 * s1)      # it narrows toward the fly
			var m := STAFF - 0.98
			var sg := 1.0 if band == 0 else -1.0
			for q in [[s0, 0.0], [s1, 0.0], [s1, h1], [s0, 0.0], [s1, h1], [s0, h0]]:
				_v(st, Vector3(0, m + sg * float(q[1]), float(q[0]) * FLY), Vector3.RIGHT, FLAG, q[0], Vector2(0, band))
	return st.commit()

## A turbine vent on a short neck: a ball of six ribs, every other one in the second colour. The foot of the neck is at the origin.
static func vent() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lathe(st, [[0.36, -0.5], [0.36, 0.5], [0.44, 0.52], [0.44, 0.6], [0.0, 0.6]], ROD, 10, func(_i): return 3.0, 0.4)
	_lathe(st, [[0.38, 0.62], [0.68, 0.84], [0.72, 1.12], [0.52, 1.42], [0.16, 1.54], [0.0, 1.54]], SPIN, 12, func(i): return float((i / 2) % 2), 0.0)
	return st.commit()

static func _lathe(st: SurfaceTool, rows: Array, what: int, sides: int, col: Callable, r: float) -> void:
	for j in rows.size() - 1:
		var r0: float = rows[j][0]; var y0: float = rows[j][1]; var r1: float = rows[j + 1][0]; var y1: float = rows[j + 1][1]
		var out := Vector2(y1 - y0, r0 - r1).normalized()
		for i in sides:
			var d0 := Vector3(cos(TAU * i / sides), 0, sin(TAU * i / sides)); var d1 := Vector3(cos(TAU * (i + 1) / sides), 0, sin(TAU * (i + 1) / sides))
			var n0 := d0 * out.x + Vector3.UP * out.y; var n1 := d1 * out.x + Vector3.UP * out.y
			var q := [[d0 * r0 + Vector3.UP * y0, n0], [d1 * r0 + Vector3.UP * y0, n1], [d1 * r1 + Vector3.UP * y1, n1], [d0 * r1 + Vector3.UP * y1, n0]]
			for t in [0, 1, 2, 0, 2, 3]: _v(st, q[t][0], q[t][1], what, 0.0, Vector2(r, col.call(i)))
