extends RefCounted
## g936 (`--no-g936` = off; PC only): windows in shade and in sun, up close.
##   walls    env361's wall windows (the backs of the plaza's buildings, the market houses' north side, the kiosk building's
##            upper floor) were one small painted picture: bars, curtains and a "glint" that never moved. They get front502's
##            glass with a room behind it, dark in the ones whose light is off, so they show the sky and shift as you walk past.
##   market   half of the market houses' upstairs windows were a grey film over the bare wall (front503 had only given the lit ones
##            a room): the same glass with a dark room behind it (front503.gd kit()).
##   glasshouse  the gardens' three greenhouses had flat tan boards for panes: see greenhouse.gdshader (front503.gd build()).
##   pilasters   the plaza shops' wall strips were spaced without a look at the windows and ran across some of them: each storey's
##            piece now stands in the nearest gap (plaza.gd shop()). They never had a collider.
##   aside    a fuse box stood on the corner of a window behind the plaza, and a notice board half under its neighbour's shutter
##            (look64.gd dresses the walls before env361.gd adds the windows): both step into the free wall beside them.
## Same places, sizes, sills and shutters for every window.
static var ON: bool = not OS.get_cmdline_user_args().has("--no-g936") and preload("res://scripts/device.gd").tier() == "pc" and not preload("res://scripts/device.gd").lite()
const G1076 := preload("res://scripts/level/g1076/g1076.gd")
const DARK := "k_glass_2a3a48"               # the market houses' own name for the glass of a window with nobody home
const COOL := Vector3(0.6, 0.8, 1.0)         # what tints a room without a lamp
const GLARE := 0.24                          # and how much sky its glass shows
static var _sh: Shader
static var _mats := {}

const VERTEX := """void vertex() {
	// g936: a unit quad placed by its own transform: size and seed come from there
	vec3 at = MODEL_MATRIX[3].xyz;
	UV = vec2(UV.x, 1.0 - UV.y);
	UV2 = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	id = vec3(0.5, floor(fract(dot(floor(at * 2.0 + 0.5), vec3(0.37, 0.73, 0.19))) * 63.0 + 0.5) / 63.0, light);
	own = 1.0;
}
"""

## the glass for env361_kit.window(): `lit` = somebody is home
static func pane(lit: bool) -> Material:
	if _mats.has(lit): return _mats[lit]
	if _sh == null:
		var code := (load("res://scripts/level/front502/front502.gdshader") as Shader).code
		var a := code.find("void vertex()"); var b := code.find("float h1(")
		if a < 0 or b < a: push_warning("[g936] front502.gdshader has changed, left as it is"); return null
		_sh = Shader.new(); _sh.code = code.substr(0, a) + "uniform float light = 1.0;\n" + VERTEX + code.substr(b)
	var m := ShaderMaterial.new(); m.shader = _sh
	m.set_shader_parameter("light", 1.3 if lit else 0.3)
	if not lit: m.set_shader_parameter("warm", COOL); m.set_shader_parameter("glare", GLARE)
	_mats[lit] = m
	return m

## front503's list for one kit, with the dark windows of the market houses added
static func kit(todo: Dictionary, name_: String) -> Dictionary:
	if not ON or not name_.begins_with("mk_house_"): return todo
	var out := todo.duplicate(); out[DARK] = [0.5, 0.3, 0.0]
	return out

# where the greenhouse's picture has a window seen from outside, in parts of 750 (four walls, two corners, the roof)
const PANES: Array[Rect2] = [Rect2(178, 46, 117, 94), Rect2(0, 233, 114, 109), Rect2(536, 296, 44, 98), Rect2(506, 416, 34, 50),
	Rect2(508, 596, 116, 94), Rect2(638, 604, 46, 98), Rect2(90, 638, 98, 56), Rect2(183, 626, 81, 92)]
static var _panes: ArrayMesh      # shared by all of them

static func greenhouse(L: Node) -> int:
	if not ON: return 0
	var n := 0
	var g := L.find_child("RoofGardens", true, false)
	if g == null: return 0
	for mi: MeshInstance3D in g.find_children("Mesh_0*", "MeshInstance3D", true, false):
		if mi.mesh == null: continue
		var src := mi.get_active_material(0) as BaseMaterial3D
		if src == null or src.albedo_texture == null or not src.albedo_texture.resource_path.contains("greenhouse"): continue
		if _panes == null: _panes = _cut(mi.mesh.surface_get_arrays(0), src.albedo_texture)
		var f := MeshInstance3D.new(); f.name = "Panes936"; f.mesh = _panes
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; f.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		mi.add_child(f); n += 1
	return n

## the model's own triangles inside those windows, as a mesh with the glass on it
static func _cut(a: Array, tex: Texture2D) -> ArrayMesh:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var nr: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var ov := PackedVector3Array(); var on := PackedVector3Array(); var ou := PackedVector2Array()
	for t in range(0, ix.size(), 3):
		var c := (uv[ix[t]] + uv[ix[t + 1]] + uv[ix[t + 2]]) * 250.0
		if G1076.ON and G1076.roof(v[ix[t]], v[ix[t + 1]], v[ix[t + 2]]):
			var up := (v[ix[t + 2]] - v[ix[t]]).cross(v[ix[t + 1]] - v[ix[t]]).normalized()
			for i in 3: ov.append(v[ix[t + i]]); on.append(up); ou.append(uv[ix[t + i]])
			continue
		for r in PANES:
			if not (r.has_point(c) or r.has_point(uv[ix[t]] * 750.0) or r.has_point(uv[ix[t + 1]] * 750.0) or r.has_point(uv[ix[t + 2]] * 750.0)): continue
			var face := (v[ix[t + 2]] - v[ix[t]]).cross(v[ix[t + 1]] - v[ix[t]]).normalized()
			for i in 3: ov.append(v[ix[t + i]]); on.append(face); ou.append(uv[ix[t + i]])
			break
	var o := []; o.resize(Mesh.ARRAY_MAX); o[Mesh.ARRAY_VERTEX] = ov; o[Mesh.ARRAY_NORMAL] = on; o[Mesh.ARRAY_TEX_UV] = ou
	var m := ArrayMesh.new()
	if ov.is_empty(): return m
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, o)
	var mat := ShaderMaterial.new(); mat.shader = load("res://scripts/level/g936/greenhouse.gdshader"); mat.set_shader_parameter("paint", tex)
	m.surface_set_material(0, mat)
	return m

## where a 32 cm strip meant for `x` can stand in a row of [middle, half width] without covering any of it
static func beside(x: float, row: Array) -> float:
	var free := true
	for w in row: if absf(x - w[0]) < w[1] + 0.15: free = false
	if free: return x
	row.sort_custom(func(a, b): return a[0] < b[0])
	var best := x; var d := INF
	for i in row.size() - 1:
		var lo: float = row[i][0] + row[i][1]; var hi: float = row[i + 1][0] - row[i + 1][1]
		if hi - lo > 0.3 and absf((lo + hi) * 0.5 - x) < d: best = (lo + hi) * 0.5; d = absf(best - x)
	return best

const ASIDE := [[Vector3(17.9, 1.1, 45.3), Vector3(-0.66, 0, 0)], [Vector3(15.04, 1.1, 45.3), Vector3(0.25, 0, 0)]]     # where it stood, how far it steps

static func aside(T: Transform3D, x: float) -> Transform3D:
	if ON:
		var at := T * Vector3(x, 1.1, 0.0)
		for e in ASIDE: if at.distance_to(e[0]) < 0.4: return T.translated(e[1])
	return T
