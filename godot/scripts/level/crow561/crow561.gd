extends RefCounted
## crow561 (PC only, `--no-crow561` leaves it out): the first yard's crows, dirt patches and floor arrows
## (junkyard/env42.gd). The crows were two balls with flat boxes for wings, held out stiff even when sitting: now a
## bird with a neck, a stout beak, tail and feet, wings folded while it sits and open with separate tip feathers in
## flight. The dirt was a flat ellipse with a hard edge and the arrows clean slabs: the dirt now thins out into
## grains, the paint is worn through. Same places, sizes, colours, flight; nothing here collides.

static var ON: bool = not OS.get_cmdline_user_args().has("--no-crow561") and preload("res://scripts/device.gd").tier() == "pc"
const J535 := preload("res://scripts/level/jib535/jib535.gd")
const K511 := preload("res://scripts/level/kit511/kit511.gd")

static var _kept := {}

# ---------------------------------------------------------------- the crows
## Reshapes one crow from env42's pieces (body, head, beak, left and right wing). Returns the folded wings' node.
static func crow(body: MeshInstance3D, head: MeshInstance3D, beak: MeshInstance3D, wings: Array) -> MeshInstance3D:
	if not ON: return null
	if _kept.is_empty(): _make()
	body.mesh = _kept.body; body.scale = Vector3.ONE; body.position = Vector3.ZERO
	head.visible = false                       # part of the body now
	beak.mesh = _kept.beak; beak.position = Vector3(0, 0.222, -0.2); beak.rotation.x = -PI / 2 - 0.12
	for i in 2: (wings[i] as MeshInstance3D).mesh = _kept["wing%d" % i]
	var fold := MeshInstance3D.new(); fold.mesh = _kept.fold; fold.material_override = body.material_override; fold.visible = false
	fold.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(fold)
	return fold

## Sitting (wings folded) or in the air (wings open).
static func sit(c: Dictionary, sitting: bool) -> void:
	if c.get("fold") == null: return
	(c.fold as Node3D).visible = sitting
	(c.wl as Node3D).visible = not sitting; (c.wr as Node3D).visible = not sitting

static func _make() -> void:
	var st := J535._tool()
	var trunk := K511._lathe([Vector2(0, 0.17), Vector2(0.035, 0.16), Vector2(0.066, 0.12), Vector2(0.084, 0.05), Vector2(0.086, -0.02), Vector2(0.07, -0.09), Vector2(0.042, -0.15), Vector2(0.02, -0.19), Vector2(0, -0.195)])
	st.append_from(trunk, 0, Transform3D(Basis(Vector3.RIGHT, -PI / 2 + 0.35), Vector3(0, 0.115, 0.0)))
	var neck := K511._lathe([Vector2(0, 0.1), Vector2(0.03, 0.094), Vector2(0.052, 0.07), Vector2(0.058, 0.04), Vector2(0.052, 0.01), Vector2(0.056, -0.03), Vector2(0.068, -0.08), Vector2(0, -0.08)])
	st.append_from(neck, 0, Transform3D(Basis(Vector3.RIGHT, -0.62), Vector3(0, 0.185, -0.125)))
	# the tail: five long feathers in a shallow fan
	for i in 5:
		var a := (i - 2) * 0.13; var d := Vector3(sin(a), -0.12, cos(a))
		_feather(st, Vector3((i - 2) * 0.01, 0.075, 0.13), d, 0.2 - absf(i - 2) * 0.012, 0.042, 0.004 * (2 - absi(i - 2)))
	# legs and toes
	for s in [-1.0, 1.0]:
		J535._rod(st, Vector3(0.032 * s, 0.05, 0.01), Vector3(0.036 * s, 0.006, 0.0), 0.007)
		for a in [-0.5, 0.0, 0.5, PI]: J535._rod(st, Vector3(0.036 * s, 0.006, 0.0), Vector3(0.036 * s + sin(a) * 0.04, 0.003, -cos(a) * 0.04), 0.005)
	_kept.body = st.commit()
	_kept.beak = K511._lathe([Vector2(0, 0.075), Vector2(0.008, 0.066), Vector2(0.018, 0.04), Vector2(0.026, 0.0), Vector2(0.03, -0.03), Vector2(0, -0.03)])
	for i in 2:
		var w := J535._tool(); _wing(w, 1.0 if i == 0 else -1.0); _kept["wing%d" % i] = w.commit()
	# folded: a long shell on each flank, its tips crossing over the tail
	var f := J535._tool()
	var shell := K511._lathe([Vector2(0, 0.12), Vector2(0.035, 0.105), Vector2(0.058, 0.06), Vector2(0.06, 0.0), Vector2(0.046, -0.08), Vector2(0.026, -0.16), Vector2(0.008, -0.22), Vector2(0, -0.225)])
	for s in [-1.0, 1.0]:
		var b := Basis(Vector3.UP, -0.24 * s) * Basis(Vector3.RIGHT, -PI / 2 + 0.26) * Basis.from_scale(Vector3(0.42, 1, 1))
		f.append_from(shell, 0, Transform3D(b, Vector3(0.063 * s, 0.135, 0.0)))
	_kept.fold = f.commit()

## An open wing 0.34 long about its middle (the wing pivots at the shoulder): a cambered arm, then five loose tips.
static func _wing(st: SurfaceTool, s: float) -> void:
	var line := [[-0.19, -0.075, 0.115, 0.0, 0.02], [-0.06, -0.09, 0.12, 0.018, 0.016], [0.06, -0.08, 0.1, 0.02, 0.01]]
	for i in line.size() - 1:
		var a: Array = line[i]; var b: Array = line[i + 1]
		for up in [1.0, -1.0]:
			var q := [Vector3(a[0] * s, a[3], a[1]), Vector3(b[0] * s, b[3], b[1]), Vector3(b[0] * s, b[3] + b[4] * up, lerpf(b[1], b[2], 0.3)), Vector3(a[0] * s, a[3] + a[4] * up, lerpf(a[1], a[2], 0.3))]
			var p := [q[3], q[2], Vector3(b[0] * s, b[3], b[2]), Vector3(a[0] * s, a[3], a[2])]
			J535._face(st, q, Vector3(0, up, -0.3 * up)); J535._face(st, p, Vector3(0, up, 0.1))
	for i in 5:
		var a := lerpf(-0.12, 1.05, i / 4.0)
		_feather(st, Vector3(0.035 * s, 0.02, lerpf(-0.055, 0.05, i / 4.0)), Vector3(cos(a) * s, 0.06, sin(a)), lerpf(0.2, 0.12, i / 4.0), 0.04, 0.002 * i)

## One flat feather from `at` along `dir`, seen from both sides.
static func _feather(st: SurfaceTool, at: Vector3, dir: Vector3, len: float, wide: float, lift: float) -> void:
	var d := dir.normalized(); var x := d.cross(Vector3.UP).normalized() * wide * 0.5; var o := at + Vector3(0, lift, 0)
	for up in [1.0, -1.0]:
		var h := Vector3(0, 0.002 * up, 0)
		J535._face(st, [o - x * 0.7 + h, o + x * 0.7 + h, o + d * len * 0.8 + x + h, o + d * len * 0.8 - x + h], Vector3(0, up, 0))
		J535._face(st, [o + d * len * 0.8 - x + h, o + d * len * 0.8 + x + h, o + d * len + x * 0.3 + h, o + d * len - x * 0.3 + h], Vector3(0, up, 0))

# ---------------------------------------------------------------- marks on the floor
const MARK := """
shader_type spatial;
render_mode depth_draw_never, specular_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform bool paint = false;
varying vec3 wpos;
float hash(vec2 p) { p = fract(p * vec2(0.1031, 0.1130)); p += dot(p, p.yx + 33.33); return fract((p.x + p.y) * p.x * 7.13); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = wpos.xz + 200.0;
	float wide = noise(p * 0.9) * 0.6 + noise(p * 2.7) * 0.4;
	float fine = noise(p * 9.0) * 0.6 + noise(p * 31.0) * 0.4;
	float far = smoothstep(14.0, 40.0, length(CAMERA_POSITION_WORLD - wpos));
	fine = mix(fine, 0.5, far);        // no grain left to crawl at a distance
	ALBEDO = tint.rgb * mix(0.86, 1.1, fine);
	ROUGHNESS = 0.95;
	if (paint) {
		vec2 e = min(UV, 1.0 - UV) * vec2(2.0, 0.42);           // metres from the stroke's edge
		float edge = smoothstep(0.0, 0.03, min(e.x, e.y) - (fine - 0.35) * 0.04);
		float worn = smoothstep(0.24, 0.42, wide * 0.55 + fine * 0.45);
		ALPHA = tint.a * edge * mix(0.18, 1.0, worn);
	} else {
		float r = length(UV * 2.0 - 1.0) + (wide - 0.5) * 0.7;
		float body = 1.0 - smoothstep(0.45, 0.95, r);
		ALPHA = tint.a * body * mix(0.55, 1.25, smoothstep(0.3, 0.7, fine * 0.5 + wide * 0.5));
	}
}
"""

## The floor mark's mesh (a flat sheet the size of the old piece) and material, or the old ones.
static func mark_mesh(old: Mesh, size: Vector2) -> Mesh:
	if not ON: return old
	var pm := PlaneMesh.new(); pm.size = size
	return pm

static func mark_mat(old: StandardMaterial3D, paint: bool) -> Material:
	if not ON: return old
	if not _shader: _shader = Shader.new(); _shader.code = MARK
	var m := ShaderMaterial.new(); m.shader = _shader
	m.set_shader_parameter("tint", old.albedo_color); m.set_shader_parameter("paint", paint)
	return m
static var _shader: Shader
