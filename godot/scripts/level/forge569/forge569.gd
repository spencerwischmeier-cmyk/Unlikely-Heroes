extends RefCounted
## forge569 (`--no-forge569` = off, PC only): the full-screen gun level-up scene (ui/upgrade_cutaway.gd), finished. The colour
## at the screen's edge fades instead of stepping through six rings; the energy bolts are one unbroken soft-edged ribbon that
## starts behind the gun, not chopped slabs beginning in mid-air; the scrap flying in is nuts, washers and cogs that take the
## light; the gun's metal has a dim studio to reflect. Same timing, layout, words, sound, colours, glow and tonemap.
const Device := preload("res://scripts/device.gd")
static var ON: bool = not OS.get_cmdline_user_args().has("--no-forge569")
static var _kept := {}
const SEGS := 9

static func on() -> bool:
	return ON and not Device.lite()

# ---------------------------------------------------------------- soft discs
static func _radial(key: String, stops: Array) -> GradientTexture2D:
	if not _kept.has(key):
		var g := Gradient.new(); var at := PackedFloat32Array(); var col := PackedColorArray()
		for s in stops: at.append(s[0]); col.append(Color(1, 1, 1, s[1]))
		g.offsets = at; g.colors = col; g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
		var t := GradientTexture2D.new(); t.gradient = g; t.width = 512; t.height = 512
		t.fill = GradientTexture2D.FILL_RADIAL; t.fill_from = Vector2(0.5, 0.5); t.fill_to = Vector2(1.0, 0.5); _kept[key] = t
	return _kept[key]

## the disc behind the gun: as bright in the middle, gone well before its edge
static func halo() -> Texture2D:
	return _radial("halo", [[0.0, 1.0], [0.14, 0.82], [0.28, 0.6], [0.45, 0.4], [0.64, 0.19], [0.83, 0.05], [1.0, 0.0]])

## the gun's colour at the edge of the screen: a sheet under the words. Grain of one brightness step keeps the dark fade from banding
static func edge(over: Control) -> ColorRect:
	if not _kept.has("shader"):
		var sh := Shader.new(); sh.code = """shader_type canvas_item;
uniform vec4 tone : source_color = vec4(0.0);
uniform float aspect = 1.78;
void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0) / (0.5 * length(vec2(aspect, 1.0)));
	float k = smoothstep(0.38, 1.05, length(p));
	float g = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) - 0.5;
	COLOR = vec4(tone.rgb + g / 90.0, 0.36 * k);
}"""
		_kept["shader"] = sh
	var r := ColorRect.new(); r.set_anchors_preset(Control.PRESET_FULL_RECT); r.mouse_filter = Control.MOUSE_FILTER_IGNORE; r.show_behind_parent = true
	var m := ShaderMaterial.new(); m.shader = _kept["shader"]; r.material = m; over.add_child(r)
	return r

static func tint(r: ColorRect, tone: Color) -> void:
	r.material.set_shader_parameter("tone", tone); r.material.set_shader_parameter("aspect", r.size.x / maxf(r.size.y, 1.0))

# ---------------------------------------------------------------- the bolts
## `n` bolts out from behind the gun, `power` long and wide, as the old mesh had them
static func bolts(n: int, power: float, c: Color) -> ArrayMesh:
	var v := PackedVector3Array(); var col := PackedColorArray(); var idx := PackedInt32Array()
	for k in n:
		var a := TAU * k / n + randf_range(-0.25, 0.25)
		_bolt(v, col, idx, Vector2(cos(a), sin(a)) * 0.12, a, randf_range(0.9, 1.9) * power + 0.23, 0.045 * power, c, true)
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_COLOR] = col; arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

static func _bolt(v: PackedVector3Array, col: PackedColorArray, idx: PackedInt32Array, from: Vector2, ang: float, length: float, w: float, c: Color, forks: bool) -> void:
	var pts := PackedVector2Array([from]); var dir := Vector2(cos(ang), sin(ang))
	for i in SEGS: pts.append(pts[i] + dir.rotated(randf_range(-0.6, 0.6)) * length / SEGS)
	# across the ribbon: a wide faint fringe, the body, and a white-hot thread along the middle
	var rows := [[-1.7, 0.0, 0.0], [-0.8, 0.42, 0.0], [-0.22, 0.8, 0.5], [0.22, 0.8, 0.5], [0.8, 0.42, 0.0], [1.7, 0.0, 0.0]]
	var base := v.size(); var wide := rows.size()
	for i in pts.size():
		var f := float(i) / SEGS
		var d0 := (pts[i] - pts[i - 1]).normalized() if i > 0 else (pts[1] - pts[0]).normalized()
		var d1 := (pts[i + 1] - pts[i]).normalized() if i < SEGS else d0
		var side := (d0 + d1).normalized().orthogonal() / maxf(0.6, sqrt(maxf(0.0, (1.0 + d0.dot(d1)) * 0.5)))       # one shared edge at each bend, so it never breaks
		var half := w * (1.0 - f) * (smoothstep(0.0, 0.25, f + 0.08) if forks else 1.0)
		var a := (1.0 - f * 0.9) * (smoothstep(-0.02, 0.16, f) if forks else 1.0)
		for r in rows:
			var p := pts[i] + side * half * float(r[0])
			v.append(Vector3(p.x, p.y, 0.0)); col.append(Color(c.lerp(Color.WHITE, float(r[2])), a * float(r[1])))
	for i in SEGS:
		for k in wide - 1:
			var q := base + i * wide + k
			for j in [q, q + 1, q + wide, q + wide, q + 1, q + wide + 1]: idx.append(j)
	if forks and randf() < 0.6:
		_bolt(v, col, idx, pts[4], ang + randf_range(-0.9, 0.9), length * 0.45, w * 0.39, c, false)

# ---------------------------------------------------------------- the scrap
## nut, washer, cog: the size of the box, ring and wedge they replace
static func scrap(i: int) -> Mesh:
	if not _kept.has(i):
		var out := PackedVector2Array(); var hole := 0.022; var h := 0.034
		match i:
			0: for k in 6: out.append(Vector2.from_angle(TAU * k / 6.0) * 0.05)
			1: hole = 0.028; h = 0.014; for k in 24: out.append(Vector2.from_angle(TAU * k / 24.0) * 0.052)
			_:
				hole = 0.016; h = 0.022
				for k in 8:
					for t in [[0.04, 0.0], [0.056, 0.22], [0.056, 0.48], [0.04, 0.7]]: out.append(Vector2.from_angle(TAU * (k + float(t[1])) / 8.0) * float(t[0]))
		_kept[i] = _ring(out, hole, h)
	return _kept[i]

## a flat piece with outline `out`, a round hole, bevelled edges, `h` thick
static func _ring(out: PackedVector2Array, hole: float, h: float) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_smooth_group(-1)
	var n := out.size(); var y := h * 0.5; var bv := 0.006
	for i in n:
		var p := out[i]; var q := out[(i + 1) % n]
		var a := p.normalized() * hole; var b := q.normalized() * hole
		var pi := p * (1.0 - bv / p.length()); var qi := q * (1.0 - bv / q.length())
		_face(st, [_v(p, -y + bv), _v(q, -y + bv), _v(q, y - bv), _v(p, y - bv)], _v((p + q) * 0.5, 0.0))
		_face(st, [_v(a, -y), _v(b, -y), _v(b, y), _v(a, y)], -_v((a + b) * 0.5, 0.0))
		for s in [-1.0, 1.0]:
			_face(st, [_v(a, s * y), _v(b, s * y), _v(qi, s * y), _v(pi, s * y)], Vector3(0, s, 0))
			_face(st, [_v(pi, s * y), _v(qi, s * y), _v(q, s * (y - bv)), _v(p, s * (y - bv))], _v(p.normalized(), s))
	st.generate_normals()
	return st.commit()

static func _v(p: Vector2, y: float) -> Vector3: return Vector3(p.x, y, p.y)

static func _face(st: SurfaceTool, c: Array, out: Vector3) -> void:
	if ((c[1] - c[0]) as Vector3).cross(c[2] - c[0]).dot(out) > 0.0: c.reverse()       # front faces are clockwise
	for k in [0, 1, 2, 0, 2, 3]: st.add_vertex(c[k])

## scrap takes the scene's light, with enough of its own to read in the dark as before
static func scrap_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.metallic = 0.35; m.roughness = 0.4
	m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = 0.45
	return m

# ---------------------------------------------------------------- the studio
## only for reflections: dark, with one soft light panel overhead and a low strip on each side. The backdrop stays the plain void
static func studio(env: Environment) -> void:
	if not _kept.has("sky"):
		var w := 64; var h := 32; var im := Image.create(w, h, false, Image.FORMAT_RGBH)
		for y in h:
			for x in w:
				var up := 1.0 - float(y) / h * 2.0; var a := absf(wrapf((float(x) / w - 0.25) * TAU, -PI, PI))
				var k := 0.10 + 0.10 * maxf(up, 0.0) + 1.5 * smoothstep(0.45, 0.62, up) * smoothstep(0.92, 0.8, up) * smoothstep(1.5, 1.1, a)
				k += 0.7 * smoothstep(0.32, 0.2, absf(a - 1.9)) * smoothstep(0.5, 0.3, absf(up))
				im.set_pixel(x, y, Color(k, k, k * 1.06))
		var sm := PanoramaSkyMaterial.new(); sm.panorama = ImageTexture.create_from_image(im)
		var s := Sky.new(); s.sky_material = sm; s.radiance_size = Sky.RADIANCE_SIZE_128; _kept["sky"] = s
	env.sky = _kept["sky"]; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
