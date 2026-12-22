extends RefCounted
## w650's three small meshes and the one shader they share: a rim tram car, a hover car and a set of traffic lights.
## Seen from 110-300 m, so the shapes are plain and the lamps a little oversized. Forward is -Z, up +Y.
## UV.x says what a face is (PAINT: vertex colour x instance colour), UV.y picks a lamp of the traffic lights.

const W651 := preload("res://scripts/level/w651/w651.gd")

enum { PAINT, TRIM, GLASS, WINDOW, HEAD, TAIL, SIGNAL }

const CODE := """
shader_type spatial;
render_mode cull_back;
// INSTANCE_CUSTOM: x = the window lamps' power (0..1), y = the lamp that is lit (0 red, 1 amber, 2 green, 3 none), z = brake lamps
varying flat vec2 what;
varying flat vec4 cust;
varying flat vec3 tint;

vec3 lit_from(vec3 c) {      // screen colours to light: only Compatibility takes them as they are
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
#else
	return c;
#endif
}

void vertex() { what = UV; cust = INSTANCE_CUSTOM; tint = COLOR.rgb; }

void fragment() {
	int k = int(what.x + 0.5);
	vec3 c = tint;
	vec3 e = vec3(0.0);
	float rough = 0.55;
	if (k == 1) { c = vec3(0.2, 0.22, 0.26); }
	else if (k == 2) { c = vec3(0.16, 0.2, 0.27); rough = 0.2; }
	else if (k == 3) { c = vec3(0.16, 0.2, 0.27); rough = 0.25; e = vec3(1.0, 0.82, 0.55) * cust.x; }
	else if (k == 4) { c = vec3(0.7); e = vec3(1.0, 0.95, 0.82); }
	else if (k == 5) { c = vec3(0.35, 0.05, 0.04); e = vec3(1.0, 0.16, 0.1) * mix(0.45, 1.0, cust.z); }
	else if (k == 6) {
		vec3 lamp = what.y < 0.5 ? vec3(1.0, 0.16, 0.1) : (what.y < 1.5 ? vec3(1.0, 0.68, 0.12) : vec3(0.2, 1.0, 0.45));
		float lit = 1.0 - step(0.5, abs(what.y - cust.y));
		c = lamp * 0.16; e = lamp * lit;
	}
	ALBEDO = lit_from(c);
	EMISSION = lit_from(e);
	ROUGHNESS = rough;
	METALLIC = 0.0;
}
"""

static var _mat: ShaderMaterial

static func material() -> ShaderMaterial:
	if _mat == null:
		var sh := Shader.new(); sh.code = W651.patch(CODE, 0.95) if W651.on() else CODE      # w651: the cloud shadows fall on them too
		_mat = ShaderMaterial.new(); _mat.shader = sh
	return _mat

static func _quad(st: SurfaceTool, q: Array, col: Color, kind: int, sub := 0.0) -> void:      # corners clockwise seen from outside
	var n: Vector3 = ((q[2] as Vector3) - (q[0] as Vector3)).cross((q[1] as Vector3) - (q[0] as Vector3))
	if n.length_squared() < 1e-9: n = ((q[3] as Vector3) - (q[0] as Vector3)).cross((q[2] as Vector3) - (q[0] as Vector3))
	n = n.normalized()
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_color(col); st.set_uv(Vector2(kind, sub)); st.set_normal(n); st.add_vertex(q[i])

static func _box(st: SurfaceTool, c: Vector3, s: Vector3, col: Color, kind := PAINT) -> void:
	var h := s * 0.5
	for ax in 3:
		for sg in [-1.0, 1.0]:
			var n := Vector3.ZERO; n[ax] = sg
			var u := Vector3.ZERO; u[(ax + 1) % 3] = 1.0
			var v := n.cross(u)
			var q := [c + (n - u - v) * h, c + (n - u + v) * h, c + (n + u + v) * h, c + (n + u - v) * h]
			_quad(st, q, col, kind)

## A body along z: each station is [z, half width, y0, y1, ..] (every station the same number of heights, bottom to top), the
## side strip between two heights and the lid take faces.call(station, strip) -> [colour, kind]; strip -1 = the floor,
## the last strip = the roof. The ends are closed with the first and last station's strips, `ends` = [front kind, back kind].
static func _hull(st: SurfaceTool, stations: Array, faces: Callable) -> void:
	var rows: int = (stations[0] as Array).size() - 2
	for j in stations.size() - 1:
		var a: Array = stations[j]; var b: Array = stations[j + 1]
		for sg in [-1.0, 1.0]:
			for r in rows - 1:
				var f: Array = faces.call(j, r)
				var wa0 := _w(a, r, rows); var wa1 := _w(a, r + 1, rows); var wb0 := _w(b, r, rows); var wb1 := _w(b, r + 1, rows)
				var q := [Vector3(wa0 * sg, a[2 + r], a[0]), Vector3(wa1 * sg, a[3 + r], a[0]), Vector3(wb1 * sg, b[3 + r], b[0]), Vector3(wb0 * sg, b[2 + r], b[0])]
				if sg > 0.0: q.reverse()
				_quad(st, q, f[0], f[1])
		var top: Array = faces.call(j, rows - 1); var low: Array = faces.call(j, -1)
		var t := rows - 1
		_quad(st, [Vector3(-_w(a, t, rows), a[2 + t], a[0]), Vector3(_w(a, t, rows), a[2 + t], a[0]), Vector3(_w(b, t, rows), b[2 + t], b[0]), Vector3(-_w(b, t, rows), b[2 + t], b[0])], top[0], top[1])
		_quad(st, [Vector3(-_w(b, 0, rows), b[2], b[0]), Vector3(_w(b, 0, rows), b[2], b[0]), Vector3(_w(a, 0, rows), a[2], a[0]), Vector3(-_w(a, 0, rows), a[2], a[0])], low[0], low[1])
	for e in 2:
		var s: Array = stations[0 if e == 0 else stations.size() - 1]
		for r in rows - 1:
			var f: Array = faces.call(-1 if e == 0 else -2, r)
			var q := [Vector3(_w(s, r, rows), s[2 + r], s[0]), Vector3(_w(s, r + 1, rows), s[3 + r], s[0]), Vector3(-_w(s, r + 1, rows), s[3 + r], s[0]), Vector3(-_w(s, r, rows), s[2 + r], s[0])]
			if e == 1: q.reverse()
			_quad(st, q, f[0], f[1])

static func _w(s: Array, r: int, rows: int) -> float:      # the floor and the lid are a little narrower than the sides
	return float(s[1]) * (0.86 if r == 0 or r == rows - 1 else 1.0)

const TRAM_LEN := 5.2

## One tram car, centred, 5.2 x 2.4 x 2.0 m, with the arm that holds it to the deck's service band (on its -X side).
static func tram() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var L2 := TRAM_LEN * 0.5
	var ss := []
	# nose, door posts and windows: strips are skirt, stripe, windows, eave, then the roof
	for z in [-L2, -L2 + 0.35, -1.45, -1.25, -0.15, 0.15, 1.25, 1.45, L2 - 0.35, L2]:
		var end: bool = absf(z) == L2
		ss.append([z, 0.84 if end else 1.0, -1.0 if end else -1.15, -0.8, -0.2, 0.75, 1.0 if end else 1.2])
	var cream := Color(0.95, 0.92, 0.84)
	var faces := func(j: int, r: int) -> Array:
		if r == -1: return [Color.WHITE, TRIM]
		if r == 0: return [Color.WHITE, TRIM]
		if r == 1: return [Color.WHITE, PAINT]                       # the line's colour
		if r == 2: return [cream, WINDOW if j in [-1, -2, 1, 3, 5, 7] else PAINT]
		return [cream if r == 3 else Color(0.8, 0.8, 0.78), PAINT]
	_hull(st, ss, faces)
	_box(st, Vector3(-1.7, -0.05, 0), Vector3(1.6, 0.22, 0.9), Color.WHITE, TRIM)      # the arm
	_box(st, Vector3(0, 1.28, 0), Vector3(0.9, 0.2, 2.6), Color.WHITE, TRIM)           # roof gear
	return st.commit()

## One hover car, its pads on y 0, 4.4 x 1.9 x 1.5 m.
static func car() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body := [[-2.2, 0.8, 0.35, 0.5, 0.72, 0.78], [-1.9, 0.94, 0.3, 0.45, 0.8, 0.88], [1.8, 0.94, 0.3, 0.45, 0.86, 0.96], [2.2, 0.84, 0.35, 0.5, 0.8, 0.88]]
	_hull(st, body, func(j: int, r: int) -> Array:
		if r <= 0: return [Color.WHITE, TRIM]
		if j == -1 and r == 1: return [Color.WHITE, HEAD]
		if j == -2 and r == 1: return [Color.WHITE, TAIL]
		return [Color.WHITE, PAINT])
	var cab := [[-1.05, 0.8, 0.86, 0.9, 0.95], [-0.35, 0.78, 0.86, 1.4, 1.5], [0.95, 0.78, 0.9, 1.42, 1.52], [1.6, 0.8, 0.9, 0.94, 0.99]]
	_hull(st, cab, func(j: int, r: int) -> Array:
		if r == 2 and j == 1: return [Color(0.92, 0.92, 0.92), PAINT]
		return [Color.WHITE, GLASS])
	for z in [-1.3, 1.3]: _box(st, Vector3(0, 0.17, z), Vector3(1.5, 0.34, 1.0), Color.WHITE, TRIM)
	return st.commit()

## Traffic lights on a post: three lamps on each of the four sides of the head. INSTANCE_CUSTOM.y = the lamp that is lit.
static func lights() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, Vector3(0, 0.15, 0), Vector3(0.6, 0.3, 0.6), Color.WHITE, TRIM)
	_box(st, Vector3(0, 2.0, 0), Vector3(0.2, 3.7, 0.2), Color.WHITE, TRIM)
	_box(st, Vector3(0, 5.1, 0), Vector3(1.0, 2.9, 1.0), Color.WHITE, TRIM)
	_box(st, Vector3(0, 6.65, 0), Vector3(1.25, 0.16, 1.25), Color.WHITE, TRIM)
	for s in 4:
		var n := Vector3(0, 0, 1).rotated(Vector3.UP, s * PI * 0.5); var u := Vector3.UP.cross(n)
		for k in 3:
			var c := Vector3(0, 6.0 - k * 0.9, 0) + n * 0.56
			for i in 8:
				var a0 := TAU * i / 8.0; var a1 := TAU * (i + 1) / 8.0
				for p in [c, c + (u * cos(a1) + Vector3.UP * sin(a1)) * 0.4, c + (u * cos(a0) + Vector3.UP * sin(a0)) * 0.4]:
					st.set_color(Color.WHITE); st.set_uv(Vector2(SIGNAL, k)); st.set_normal(n); st.add_vertex(p)
	return st.commit()
