extends RefCounted
## far586 (level 1, PC): the two lighthouses and the decks of the eight far floating districts (docks/sky.gd). The lighthouses
## were six smooth drums with a glowing ball resting on top, the decks bare white twenty-sided discs, and each deck's red
## beacon a ball hovering over the rim. Same places, sizes and colours, now with form:
##   lighthouse  mouldings between the red and white bands, stone courses, a window in each band, a gallery with a parapet
##               and a lantern room with bars round the same lamp
##   deck        a kerb, a round edge with a dark service band, paving in rings; the beacon sits in a cup on the rim
## One draw per lighthouse body and per deck. Lines fade out below a pixel. Nothing new glows. `--no-far586` = as before.
## g631: the rod on the roof stays about a pixel wide, so it no longer comes and goes (`--no-g631`). Not the lantern bars: wider
## ones would dim the lamp.

const Device := preload("res://scripts/device.gd")
const G1153 := preload("res://scripts/level/g1153/g1153.gd")      # the rock under each lighthouse

const CODE := """
shader_type spatial;
render_mode cull_back;
uniform bool tower = false;
varying vec3 lp;
varying vec3 ln;
uniform float g631 = 1.0;
#include "res://scripts/level/g630/g630_thin.gdshaderinc"

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
// a line of half width w at distance d, never thinner than a pixel but fainter instead
float line(float d, float w, float px) {
	float hw = max(w, px * 0.5);
	return (1.0 - smoothstep(hw - px * 0.5, hw + px * 0.5, d)) * min(w / hw, 1.0);
}

void vertex() {
	lp = VERTEX; ln = NORMAL;
	if (tower && abs(PROJECTION_MATRIX[2][3]) > 0.5) VERTEX = g630_thin(VERTEX, CUSTOM0 * vec4(1.0, 1.0, 1.0, g631), MODEL_MATRIX, MODELVIEW_MATRIX, 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y));
}

void fragment() {
	vec3 c = COLOR.rgb;
	float px = max(length(dFdx(lp)), length(dFdy(lp)));
	float show = clamp(1.5 - px * 1.2, 0.0, 1.0);
	float rad = max(length(lp.xz), 0.01);
	float turn = atan(lp.z, lp.x) / TAU + 0.5;
	float rough = 0.5;
	if (tower) {
		if (lp.y < 95.0) {
			float row = floor(lp.y / 2.0);
			float a = (turn + mod(row, 2.0) / 28.0) * 14.0;      // 14 blocks to a course, every other course shifted by half
			float joint = max(line(abs(fract(lp.y / 2.0 + 0.5) - 0.5) * 2.0, 0.07, px), line(abs(fract(a + 0.5) - 0.5) * TAU / 14.0 * rad, 0.07, px));
			c *= mix(1.0, 0.93 + 0.13 * hash(vec2(mod(floor(a), 14.0), row)), show);
			c *= 1.0 - 0.28 * joint;
			c *= mix(1.0, 0.9, smoothstep(7.0, 0.0, mod(lp.y, 16.0)) * 0.6);      // weather streaked off each moulding
			// one tall window a band, climbing round the tower
			float k = floor(lp.y / 16.0);
			vec2 w = vec2((fract(turn - k * 0.18 + 0.5) - 0.5) * TAU * rad, lp.y - k * 16.0 - 8.0);
			vec2 q = abs(w) - vec2(0.55, 1.1);
			float d = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - 0.35;
			c = mix(c, vec3(0.93, 0.9, 0.84), 1.0 - smoothstep(0.4 - px * 0.5, 0.4 + px * 0.5, d));
			float pane = 1.0 - smoothstep(-px * 0.5, px * 0.5, d);
			c = mix(c, vec3(0.09, 0.12, 0.17), pane);
			rough = mix(rough, 0.2, pane);
		}
	} else if (ln.y > 0.7) {
		float ring = floor(rad / 3.0);
		float n = max(6.0, floor(ring * 5.0));
		float a = (turn + ring * 0.13) * n;
		float joint = max(line(abs(fract(rad / 3.0 + 0.5) - 0.5) * 3.0, 0.06, px), line(abs(fract(a + 0.5) - 0.5) * TAU / n * rad, 0.06, px));
		c *= mix(1.0, 0.9 + 0.14 * hash(vec2(mod(floor(a), n), ring)), show);
		c *= 1.0 - 0.3 * joint;
	} else if (abs(ln.y) < 0.7) {
		float a = turn * 40.0;
		c *= 1.0 - 0.35 * line(abs(fract(a + 0.5) - 0.5) * TAU / 40.0 * rad, 0.09, px);
		c *= mix(1.0, 0.93 + 0.1 * hash(vec2(floor(a), 3.0)), show);
	}
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	c = mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));      // screen colours to light: only Compatibility takes them as they are
#endif
	ALBEDO = c;
	ROUGHNESS = rough;
	METALLIC = tower ? 0.3 : 0.4;
}
"""

const DECK := Color(0.82, 0.84, 0.86)
const WHITE := Color(0.92, 0.9, 0.86)
const RED := Color(0.8, 0.28, 0.2)
const STEEL := Color(0.2, 0.22, 0.27)
static var _mats := {}

static func on() -> bool:
	return Device.tier() == "pc" and not OS.get_cmdline_user_args().has("--no-far586")

static func _mat(tower: bool) -> ShaderMaterial:
	if not _mats.has(tower):
		var sh: Shader = preload("res://scripts/level/o618/once618.gd").of(G1153.tower(CODE))   # o618: one object a text
		var m := ShaderMaterial.new(); m.shader = sh; m.set_shader_parameter("tower", tower)
		m.set_shader_parameter("g631", 0.0 if OS.get_cmdline_user_args().has("--no-g631") else 1.0)
		_mats[tower] = m
	return _mats[tower]

## Turns a profile round the y axis through `at`. rows: [radius, height, colour of the strip that starts here]
static func _lathe(st: SurfaceTool, rows: Array, sides: int, at := Vector3.ZERO) -> void:
	for j in rows.size() - 1:
		var r0: float = rows[j][0]; var y0: float = rows[j][1]; var r1: float = rows[j + 1][0]; var y1: float = rows[j + 1][1]
		var out := Vector2(y1 - y0, r0 - r1).normalized()      # radial, up: outside is on the right going up the profile
		for i in sides:
			var a0 := TAU * i / sides; var a1 := TAU * (i + 1) / sides
			var d0 := Vector3(cos(a0), 0, sin(a0)); var d1 := Vector3(cos(a1), 0, sin(a1))
			var n0 := d0 * out.x + Vector3.UP * out.y; var n1 := d1 * out.x + Vector3.UP * out.y
			var q := [d0 * r0 + Vector3.UP * y0, d1 * r0 + Vector3.UP * y0, d1 * r1 + Vector3.UP * y1, d0 * r1 + Vector3.UP * y1]
			var qn := [n0, n1, n1, n0]
			var way := []      # g631: the way out from a thin rod's middle, and its half thickness
			for e in [[d0, r0], [d1, r0], [d1, r1], [d0, r1]]: way.append(Color(e[0].x, 0, e[0].z, e[1] if e[1] < 0.2 else 0.0))
			for t in [[0, 1, 2], [0, 2, 3]]:
				if (q[t[1]] - q[t[0]]).cross(q[t[2]] - q[t[0]]).length_squared() < 1e-9: continue      # a point on the axis
				for v in t:
					st.set_color(rows[j][2] as Color); st.set_custom(0, way[v]); st.set_normal(qn[v]); st.add_vertex(q[v] + at)

static func _box(st: SurfaceTool, c: Vector3, along: Vector3, half: Vector3, col: Color) -> void:      # along = the x axis, y up
	var z := along.cross(Vector3.UP)
	var b := Basis(along * half.x, Vector3.UP * half.y, z * half.z)
	for f in [[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.BACK, Vector3.UP], [Vector3.BACK, Vector3.RIGHT, Vector3.UP], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT]]:
		var n: Vector3 = (b * (f[0] as Vector3)).normalized()
		var q := [f[0] - f[1] - f[2], f[0] + f[1] - f[2], f[0] + f[1] + f[2], f[0] - f[1] + f[2]]
		var ok: bool = (b * (q[2] - q[0])).cross(b * (q[1] - q[0])).dot(n) >= 0.0
		for t in ([0, 1, 2, 0, 2, 3] if ok else [0, 2, 1, 0, 3, 2]):
			st.set_color(col); st.set_custom(0, Color(0, 0, 0, 0)); st.set_normal(n); st.add_vertex(c + b * (q[t] as Vector3))

static func _show(root: Node3D, st: SurfaceTool, at: Vector3, tower: bool) -> void:
	var mi := MeshInstance3D.new(); mi.mesh = st.commit(); mi.material_override = _mat(tower); mi.position = at; root.add_child(mi)

## The body, gallery, lantern bars and roof; sky.gd still adds the lamp itself and the turning beams.
static func lighthouse(root: Node3D, base: Vector3) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_HALF)
	var rows := [[0.0, 0.0, WHITE]]
	for k in 6:
		var y := k * 16.0; var r := 7.6 - k * 0.6
		var c := WHITE if k % 2 == 0 else RED
		if k > 0: rows.append_array([[r + 0.32, y - 0.35, WHITE], [r + 0.42, y, WHITE], [r + 0.32, y + 0.35, WHITE]])      # moulding
		rows.append([r, y + (0.5 if k > 0 else 0.0), c]); rows.append([r - 0.6, y + 15.5, WHITE])
	rows.append_array([[5.0, 95.0, STEEL], [6.3, 96.4, STEEL], [6.3, 96.9, WHITE], [6.1, 96.9, WHITE], [6.1, 97.5, WHITE], [6.3, 97.5, STEEL],
		[6.3, 97.75, STEEL], [5.85, 97.75, STEEL], [5.85, 96.9, STEEL], [4.4, 96.9, STEEL], [4.4, 97.1, STEEL], [0.0, 97.1, STEEL]])
	_lathe(st, rows, 48)
	for i in 8:      # lantern bars round the lamp
		var a := TAU * i / 8.0; var d := Vector3(cos(a), 0, sin(a))
		_box(st, d * 4.25 + Vector3.UP * 99.9, d, Vector3(0.09, 2.6, 0.09), STEEL)
	_lathe(st, [[4.05, 99.8, STEEL], [4.4, 99.8, STEEL], [4.4, 100.1, STEEL], [4.05, 100.1, STEEL]], 48)
	# roof: eave, the same red cone, a vent ball
	_lathe(st, [[0.0, 102.2, STEEL], [5.2, 102.2, STEEL], [5.3, 102.7, RED], [4.3, 103.2, RED], [2.6, 104.7, RED], [1.1, 106.5, STEEL], [0.7, 107.0, STEEL], [0.95, 107.5, STEEL],
		[0.7, 108.1, STEEL], [0.14, 108.5, STEEL], [0.1, 111.0, STEEL], [0.0, 111.0, STEEL]], 48)
	G1153.foot(st, _lathe, _box, 1 if base.x > 0.0 else 2)
	_show(root, st, base, true)

## A district's deck: r at the top, 3 m thick, its top at c.
static func deck(root: Node3D, c: Vector3, r: float) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_HALF)
	var low := r * 0.92
	_lathe(st, [[0.0, -3.0, STEEL], [low, -3.0, DECK], [low + 0.35, -2.75, DECK], [r - 0.55, -1.75, STEEL], [r - 0.85, -1.7, STEEL], [r - 0.75, -0.95, DECK], [r - 0.2, -0.9, DECK],
		[r, -0.7, DECK], [r, 0.35, DECK], [r - 0.15, 0.5, DECK], [r - 0.65, 0.5, DECK], [r - 0.75, 0.4, DECK], [r - 0.75, 0.0, DECK], [0.0, 0.0, DECK]], 72)
	_lathe(st, [[0.75, 0.0, STEEL], [0.55, 0.25, STEEL], [0.85, 0.75, STEEL], [0.85, 0.95, STEEL], [0.6, 0.95, STEEL]], 16, Vector3(r * 0.9, 0, 0))      # the beacon's cup
	_show(root, st, c, false)
