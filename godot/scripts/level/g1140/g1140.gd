extends RefCounted
## g1140 (level 1, PC): the next five ugliest spots seen from the normal camera, 12-25. Same places, sizes and colliders, no random
## numbers drawn. `--no-g1140` leaves out all of it, `--no-g1140-<part>` one part:
##   scrap     every plate, beam, drum and block in the junk piles was the same rust brown: the baked dirt (g647.gd) sat over the
##             rust's threshold on open faces, so the teal, red, cream and yellow paint each piece has never showed
##   kit       the Junkyard's walls, decks, posts and cars looked chalky pink: their colours were handed to the shader (kitbash) as plain
##             numbers, which it takes for light, not paint, so every colour came out washed out
##   pennants  the gardens' bunting was bare one-colour triangles: now the terrace's stitched pennants (cloth509) in the same colours
##   vend      the vending machines' windows were flat glowing blue sheets: now shelves of cans and bottles behind the glass, drawn in
##             the window's own shader (vend_window.gdshader)
##   flags     the docks' and the routes' flags were 2 cm thick tiles under a square white bar, and the docks' ones hung on nothing: now
##             a sheet of cloth with a light edge, sewn round the line, and the docks' lines are there
const Device := preload("res://scripts/device.gd")

static func on(part: String) -> bool:
	var a := OS.get_cmdline_user_args()
	if part in HELD and not a.has("--g1140-junk"): return false      # manager: the Junkyard's new colours wait for Spencer's OK
	return Device.tier() == "pc" and not Device.lite() and not a.has("--no-g1140") and not a.has("--no-g1140-" + part)

## scrap and kit change the Junkyard's whole colour look, so they stay off until Spencer says yes (`--g1140-junk` shows them)
const HELD := ["scrap", "kit"]

static func scrap(m: ShaderMaterial) -> ShaderMaterial:
	if on("scrap") and preload("res://scripts/level/g647/g647.gd").on(): m.set_shader_parameter("g1140", 1.0)
	return m

static func kit(c: Color) -> Variant: return Color(c.r, c.g, c.b) if on("kit") else Vector3(c.r, c.g, c.b)

## cloth509's pennant, stretched to the gardens' longer triangle
static var _pennant: ArrayMesh
static func pennant() -> ArrayMesh:
	if _pennant == null:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.append_from(preload("res://scripts/level/cloth509/cloth509.gd").pennant(), 0, Transform3D(Basis.from_scale(Vector3(1.0, 1.2, 1.0)), Vector3.ZERO))
		_pennant = st.commit(); _pennant.resource_name = "g1140_pennant"
	return _pennant

static var _cloth := {}   # colour code -> material
static func cloth(c: Color) -> StandardMaterial3D:
	var key := c.to_html(false)
	if not _cloth.has(key):
		var m: StandardMaterial3D = preload("res://scripts/mats.gd").cloth(c)
		m.vertex_color_use_as_albedo = true
		m.emission_enabled = true; m.emission = c * 0.12
		_cloth[key] = m
	return _cloth[key]

static func window() -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = preload("res://scripts/level/g1140/vend_window.gdshader")
	return m

## the routes kit's flags: same width, length and two materials (the flag's own cloth, the light cloth); route_life sways them as before
static func flag(path: String, old: ArrayMesh) -> ArrayMesh:
	if not path.get_file().begins_with("rt_pennant_") or old == null or old.get_surface_count() != 2 or not on("flags"): return old
	var body := _sheet(); var edge := SurfaceTool.new(); edge.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z: float in [0.003, -0.003]: _strip(edge, z)
	for j in 10:                                                      # the sleeve round the line
		var t0 := TAU * j / 10.0; var t1 := TAU * (j + 1) / 10.0; var n0 := Vector3(0, cos(t0), sin(t0)); var n1 := Vector3(0, cos(t1), sin(t1))
		var q: Array = [n0, n1].map(func(n: Vector3) -> Vector3: return Vector3(0, -0.006, 0) + n * Vector3(0, 0.017, 0.013)); var x := Vector3(0.176, 0, 0)
		_quad(edge, q[0] - x, q[0] + x, q[1] + x, q[1] - x, n0, n1)
	var m := body.commit(); m.surface_set_material(0, old.surface_get_material(0))
	edge.commit(m); m.surface_set_material(1, old.surface_get_material(1)); m.resource_name = "g1140_" + path.get_file().get_basename()
	return m

## a point of the flag: u -1..1 across, v 0..1 from the line to the tip; it hangs in two soft folds
static func _at(u: float, v: float, z: float) -> Vector3:
	return Vector3(u * lerpf(0.17, 0.004, v), -0.5 * v, z + 0.012 * sin(u * 4.2 + 0.5) * (1.0 - v) * smoothstep(0.0, 0.25, v) + 0.012 * sin(v * 4.0))

## a four-sided piece whose front looks along its normals (na at a and b, nc at c and d; without them: flat, facing +Z)
static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, na := Vector3.ZERO, nc := Vector3.ZERO) -> void:
	var g := (b - a).cross(d - a)
	if na == Vector3.ZERO: na = g.normalized() * (1.0 if g.z > 0.0 else -1.0); nc = na
	var p := [a, b, c, d]; var n := [na, na, nc, nc]
	for k: int in ([0, 2, 1, 0, 3, 2] if g.dot(na) > 0.0 else [0, 1, 2, 0, 2, 3]): st.set_normal(n[k]); st.add_vertex(p[k])

static func _sheet() -> SurfaceTool:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 8: for i in 6:
		var u0 := i / 3.0 - 1.0; var u1 := (i + 1) / 3.0 - 1.0; var v0 := j / 8.0; var v1 := (j + 1) / 8.0
		_quad(st, _at(u0, v0, 0.0), _at(u1, v0, 0.0), _at(u1, v1, 0.0), _at(u0, v1, 0.0))
	st.generate_normals()      # one soft sheet, no facets
	return st

## the light tape along both sides, 2 cm wide, on both faces
static func _strip(st: SurfaceTool, z: float) -> void:
	for s: float in [-1.0, 1.0]: for j in 8:
		var v0 := j / 8.0; var v1 := (j + 1) / 8.0
		var i0 := maxf(1.0 - 0.02 / lerpf(0.17, 0.004, v0), 0.0); var i1 := maxf(1.0 - 0.02 / lerpf(0.17, 0.004, v1), 0.0)
		var q := [_at(s * i0, v0, z), _at(s, v0, z), _at(s, v1, z), _at(s * i1, v1, z)]
		_quad(st, q[0], q[1], q[2], q[3])

## turns the flag just added to lie along the sagging line
static func along(xfs: Array, d: Vector3, sag: float, u: float) -> void:
	var x: Transform3D = xfs[-1]
	var t := (d + Vector3(0, -sag * 4.0 * (1.0 - 2.0 * u), 0)).normalized(); var z := x.basis.z
	xfs[-1] = Transform3D(Basis(t, z.cross(t), z), x.origin)

## the line between two posts the docks' flags hang on
static func cord(a: Vector3, b: Vector3, sag: float) -> MeshInstance3D:
	var J := preload("res://scripts/level/jib535/jib535.gd"); var st: SurfaceTool = J._tool(); var prev := a
	for i in range(1, 19):
		var u := i / 18.0; var p := a.lerp(b, u) + Vector3(0, -sag * 4.0 * u * (1.0 - u) , 0)
		J._rod(st, prev, p, 0.009); prev = p
	var mi := MeshInstance3D.new(); mi.name = "G1140_cord"; mi.mesh = st.commit()
	mi.material_override = preload("res://scripts/mats.gd").cloth(Color(0.42, 0.34, 0.26))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.visibility_range_end = 60.0
	return mi
